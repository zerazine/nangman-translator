using System;
using System.Collections.Generic;
using System.Collections.Concurrent;
using System.Diagnostics;
using System.Drawing;
using System.Drawing.Imaging;
using System.Runtime.InteropServices;
using System.Text;
using System.Threading;
using System.Net;
using System.Net.Sockets;
using System.Windows.Interop;

[ComImport, InterfaceType(ComInterfaceType.InterfaceIsIUnknown), Guid("a5cd92ff-29be-454c-8d04-d82879fb3f1b")]
public interface IFTRVDM {
  [PreserveSig] int IsWindowOnCurrentVirtualDesktop(IntPtr h, out bool on);
  [PreserveSig] int GetWindowDesktopId(IntPtr h, out Guid id);
  [PreserveSig] int MoveWindowToDesktop(IntPtr h, [MarshalAs(UnmanagedType.LPStruct)] Guid id);
}
[ComImport, Guid("aa509086-5ca9-4c25-8f95-589d3c07b48a")] public class FTRCVDM { }

public static class FTR {
  [StructLayout(LayoutKind.Sequential)] public struct RECT { public int L, T, R, B; }
  [StructLayout(LayoutKind.Sequential)] public struct POINT { public int X, Y; }
  [DllImport("user32.dll")] public static extern bool SetProcessDPIAware();
  [DllImport("user32.dll")] static extern bool SetProcessDpiAwarenessContext(IntPtr v);
  [DllImport("user32.dll")] static extern IntPtr SetThreadDpiAwarenessContext(IntPtr v);
  delegate bool MonEnumProc(IntPtr hMon, IntPtr hdc, IntPtr rect, IntPtr data);
  [DllImport("user32.dll")] static extern bool EnumDisplayMonitors(IntPtr hdc, IntPtr clip, MonEnumProc cb, IntPtr data);
  [DllImport("shcore.dll")] static extern int GetDpiForMonitor(IntPtr hMon, int type, out uint x, out uint y);
  public static int MonitorDpis = 0;
  static bool MixedDpi() {
    IntPtr old;
    try { old = SetThreadDpiAwarenessContext(new IntPtr(-4)); } catch { return false; }
    if (old == IntPtr.Zero) return false;
    var dpis = new HashSet<uint>();
    try {
      MonEnumProc cb = (h, d, r, p) => { uint x, y; try { if (GetDpiForMonitor(h, 0, out x, out y) == 0) dpis.Add(x); } catch { } return true; };
      EnumDisplayMonitors(IntPtr.Zero, IntPtr.Zero, cb, IntPtr.Zero);
      GC.KeepAlive(cb);
    } catch { } finally { try { SetThreadDpiAwarenessContext(old); } catch { } }
    MonitorDpis = dpis.Count;
    return dpis.Count > 1;
  }
  public static string DpiAware() {
    try { if (MixedDpi() && SetProcessDpiAwarenessContext(new IntPtr(-4))) return "monitor"; } catch { }
    return SetProcessDPIAware() ? "system" : "none";
  }
  [DllImport("user32.dll")] static extern bool GetClientRect(IntPtr h, out RECT r);
  [DllImport("user32.dll")] static extern bool ClientToScreen(IntPtr h, ref POINT p);
  [DllImport("user32.dll")] static extern bool GetCursorPos(out POINT p);
  [DllImport("user32.dll")] static extern IntPtr GetForegroundWindow();
  [DllImport("user32.dll")] static extern bool SetForegroundWindow(IntPtr h);
  [DllImport("user32.dll")] static extern bool BringWindowToTop(IntPtr h);
  [DllImport("user32.dll")] static extern bool ShowWindow(IntPtr h, int c);
  [DllImport("user32.dll")] static extern bool IsIconic(IntPtr h);
  [DllImport("user32.dll")] public static extern bool IsWindow(IntPtr h);
  [DllImport("user32.dll")] static extern bool IsWindowVisible(IntPtr h);
  [DllImport("user32.dll")] static extern uint GetWindowThreadProcessId(IntPtr h, out uint pid);
  [DllImport("user32.dll")] static extern bool AttachThreadInput(uint a, uint b, bool attach);
  [DllImport("user32.dll")] static extern short GetAsyncKeyState(int v);
  static bool ModsDown() { foreach (int k in new[] { 0x09, 0x10, 0x11, 0x12, 0x5B, 0x5C }) if ((GetAsyncKeyState(k) & 0x8000) != 0) return true; return false; }
  [DllImport("kernel32.dll")] static extern uint GetCurrentThreadId();
  [DllImport("user32.dll")] static extern int GetWindowLong(IntPtr h, int i);
  [DllImport("user32.dll")] static extern int SetWindowLong(IntPtr h, int i, int v);
  [DllImport("user32.dll")] static extern bool SetWindowPos(IntPtr h, IntPtr after, int x, int y, int cx, int cy, uint f);
  [DllImport("user32.dll")] static extern bool RegisterHotKey(IntPtr h, int id, uint mod, uint vk);
  [DllImport("user32.dll")] static extern bool UnregisterHotKey(IntPtr h, int id);
  [DllImport("user32.dll")] static extern void keybd_event(byte vk, byte scan, uint flags, UIntPtr extra);
  [DllImport("user32.dll")] static extern uint MapVirtualKey(uint code, uint type);
  delegate bool EnumProc(IntPtr h, IntPtr l);
  [DllImport("user32.dll")] static extern bool EnumWindows(EnumProc f, IntPtr l);
  [DllImport("user32.dll", CharSet = CharSet.Unicode)] static extern int GetClassName(IntPtr h, StringBuilder s, int n);

  static IFTRVDM vdm;
  public static bool FollowDesktop(IntPtr mine, IntPtr wow) {
    try {
      if (vdm == null) vdm = (IFTRVDM)new FTRCVDM();
      Guid a, b;
      if (vdm.GetWindowDesktopId(wow, out a) != 0 || a == Guid.Empty) return false;
      if (vdm.GetWindowDesktopId(mine, out b) == 0 && a == b) return true;
      return vdm.MoveWindowToDesktop(mine, a) == 0;
    } catch { return false; }
  }

  static IntPtr wowCache = IntPtr.Zero;
  static bool IsWow(IntPtr h) {
    if (h == IntPtr.Zero) return false;
    StringBuilder c = new StringBuilder(64); GetClassName(h, c, 64);
    return c.ToString() == "waApplication Window";
  }
  public static IntPtr FindWow() {
    IntPtr fg = GetForegroundWindow();
    if (fg != wowCache && IsWow(fg)) wowCache = fg;
    if (wowCache != IntPtr.Zero && IsWindow(wowCache) && IsWindowVisible(wowCache)) return wowCache;
    IntPtr found = IntPtr.Zero;
    EnumWindows(delegate(IntPtr h, IntPtr l) {
      if (!IsWindowVisible(h)) return true;
      StringBuilder c = new StringBuilder(64); GetClassName(h, c, 64);
      if (c.ToString() == "waApplication Window") { found = h; return false; }
      return true;
    }, IntPtr.Zero);
    wowCache = found;
    return found;
  }
  public static bool Framed(IntPtr h) { return h != IntPtr.Zero && (GetWindowLong(h, -16) & 0x00C00000) == 0x00C00000; }
  public static int[] ClientRect(IntPtr h) {
    RECT r; if (!GetClientRect(h, out r)) return null;
    POINT p = new POINT(); p.X = 0; p.Y = 0; ClientToScreen(h, ref p);
    return new int[] { p.X, p.Y, r.R - r.L, r.B - r.T };
  }
  public static int[] Cursor() { POINT p; GetCursorPos(out p); return new int[] { p.X, p.Y }; }
  public static IntPtr Foreground() { return GetForegroundWindow(); }
  public static void ClickThrough(IntPtr h, bool on) {
    int ex = GetWindowLong(h, -20);
    ex |= 0x80000 | 0x80;
    if (on) ex |= 0x20; else ex &= ~0x20;
    SetWindowLong(h, -20, ex);
  }
  public static void NoActivate(IntPtr h, bool on) {
    int ex = GetWindowLong(h, -20);
    if (on) ex |= 0x08000000; else ex &= ~0x08000000;
    SetWindowLong(h, -20, ex);
  }
  public static void Place(IntPtr h, int x, int y, int w, int hh) { SetWindowPos(h, new IntPtr(-1), x, y, w, hh, 0x0010); }
  public static void Focus(IntPtr h) {
    if (h == IntPtr.Zero || !IsWindow(h)) return;
    if (IsIconic(h)) ShowWindow(h, 9);
    IntPtr fg = GetForegroundWindow();
    uint pid;
    uint a = GetCurrentThreadId(), b = GetWindowThreadProcessId(fg, out pid);
    bool att = (b != 0 && a != b) && !ModsDown() && AttachThreadInput(a, b, true);
    BringWindowToTop(h); SetForegroundWindow(h);
    if (att) AttachThreadInput(a, b, false);
  }
  static void Key(byte vk, bool up) { keybd_event(vk, (byte)MapVirtualKey(vk, 0), up ? 2u : 0u, UIntPtr.Zero); }
  public static void Tap(byte vk) { Key(vk, false); Thread.Sleep(15); Key(vk, true); }
  public static void CtrlV() { Key(0x11, false); Thread.Sleep(10); Key(0x56, false); Thread.Sleep(15); Key(0x56, true); Thread.Sleep(10); Key(0x11, true); }
  public static Action<int> OnHotKey;
  static bool hooked = false;
  public static bool Hotkey(IntPtr h, bool on) {
    if (!hooked) { HwndSource s = HwndSource.FromHwnd(h); if (s != null) { s.AddHook(Hook); hooked = true; } }
    if (on) return RegisterHotKey(h, 7, 0x4 | 0x4000, 0x0D);
    UnregisterHotKey(h, 7); return true;
  }
  public static bool HotkeyEnter(IntPtr h, bool on) {
    if (!hooked) { HwndSource s = HwndSource.FromHwnd(h); if (s != null) { s.AddHook(Hook); hooked = true; } }
    if (on) return RegisterHotKey(h, 8, 0x4000, 0x0D);
    UnregisterHotKey(h, 8); return true;
  }
  static IntPtr Hook(IntPtr hwnd, int msg, IntPtr w, IntPtr l, ref bool handled) {
    if (msg == 0x0312 && OnHotKey != null) { OnHotKey(w.ToInt32()); handled = true; }
    return IntPtr.Zero;
  }

  public const int CELL = 3, HEAD = 10, PAYLOAD = 130;
  public static ConcurrentQueue<string> Records = new ConcurrentQueue<string>();
  public static volatile string Status = "시작 전";
  public static volatile int Packets = 0, Drops = 0;
  public static long LastPacketTick = 0;
  public static int SincePacket() { return LastPacketTick == 0 ? int.MaxValue : unchecked(Environment.TickCount - (int)LastPacketTick); }
  static Thread worker;
  static int lastSeq = -1;
  static List<byte> buf = new List<byte>();
  static bool skipToNl = false;
  public static volatile int Mode = 0;
  static int FailStreak = 0;
  public static void Start() {
    if (worker != null) return;
    worker = new Thread(Loop); worker.IsBackground = true; worker.Priority = ThreadPriority.AboveNormal; worker.Start();
  }
  static double pitch = CELL;
  static int noSig = 0;
  static bool wantWide = false;
  public static double Pitch { get { return pitch; } }
  const int CAPH = 12, MAXP = 9;
  static void Loop() {
    int maxW = (HEAD + PAYLOAD) * MAXP + 4;
    Bitmap bmp = new Bitmap(maxW, CAPH, PixelFormat.Format32bppArgb);
    Graphics g = Graphics.FromImage(bmp);
    while (true) {
      try {
        IntPtr wow = FindWow();
        if (wow == IntPtr.Zero) { Status = "와우 없음"; Thread.Sleep(1000); continue; }
        int[] cr = ClientRect(wow);
        if (cr == null || cr[2] < (HEAD + PAYLOAD) * 2 || cr[3] < CAPH) { Thread.Sleep(500); continue; }
        bool search = noSig >= 80;
        int w = (search || wantWide) ? maxW : (int)Math.Ceiling(pitch * (HEAD + PAYLOAD)) + 4;
        wantWide = false;
        w = Math.Min(Math.Min(w, maxW), cr[2]);
        g.CopyFromScreen(cr[0], cr[1] + cr[3] - CAPH, 0, 0, new Size(w, CAPH), CopyPixelOperation.SourceCopy);
        Read(bmp, w, search);
      } catch (Exception e) { Status = "읽기 오류: " + e.Message; Thread.Sleep(300); }
      Thread.Sleep(25);
    }
  }
  static int[] Px(BitmapData d, int x, int y) {
    int o = d.Stride * y + x * 4;
    return new int[] { Marshal.ReadByte(d.Scan0, o + 2), Marshal.ReadByte(d.Scan0, o + 1), Marshal.ReadByte(d.Scan0, o) };
  }
  static int Row(double p) { return Math.Max(0, CAPH - 1 - (int)(p / 2)); }
  static int Cx(double p, int i) { return (int)(i * p + p / 2); }
  static int[][] Cal(BitmapData d, double p, int w) {
    if (Cx(p, HEAD + PAYLOAD - 1) >= w) return null;
    int y = Row(p);
    int[][] cal = new int[4][];
    for (int k = 0; k < 4; k++) cal[k] = Px(d, Cx(p, k), y);
    if (CalOk(cal)) return cal;
    for (int c = 0; c < 3; c++) cal[0][c] = Math.Max(0, 2 * cal[1][c] - cal[2][c]);
    return CalOk(cal) ? cal : null;
  }
  static bool CalOk(int[][] cal) {
    for (int c = 0; c < 3; c++) {
      if (!(cal[0][c] < cal[1][c] - 14 && cal[1][c] < cal[2][c] - 14 && cal[2][c] < cal[3][c] - 14)) return false;
      if (Math.Abs(cal[0][c] - cal[0][0]) > 30 || Math.Abs(cal[3][c] - cal[3][0]) > 30) return false;
    }
    return true;
  }
  static bool Try(BitmapData d, double p, int[][] cal, int m, bool peek, out int[] vals, out int seq, out int n, out int sum, ref bool lenBad, ref bool dup) {
    vals = null; seq = -1; n = 0; sum = 0;
    int[][] pal = null;
    if (m > 0) {
      double s = m * 0.25, fg = 0.5 * s, fb = 0.625 * s;
      pal = new int[64][];
      for (int v = 0; v < 64; v++) {
        double r = cal[v >> 4][0], g = cal[(v >> 2) & 3][1], b = cal[v & 3][2];
        double g2 = g + fg * (r - g), b2 = b + fb * (r - g);
        pal[v] = new int[] { (int)r, (int)Math.Max(0, Math.Min(255, g2)), (int)Math.Max(0, Math.Min(255, b2)) };
      }
    }
    int y = Row(p);
    Func<int, int> V = delegate(int i) {
      int[] px = Px(d, Cx(p, i), y);
      if (pal == null) {
        int v = 0;
        for (int c = 0; c < 3; c++) {
          int lv = 0, best = 9999;
          for (int k = 0; k < 4; k++) { int dd = Math.Abs(px[c] - cal[k][c]); if (dd < best) { best = dd; lv = k; } }
          v = v * 4 + lv;
        }
        return v;
      }
      int bv = 0, bd = int.MaxValue;
      for (int v = 0; v < 64; v++) { int dr = px[0] - pal[v][0], dg = px[1] - pal[v][1], db = px[2] - pal[v][2]; int dd = dr * dr + dg * dg + db * db; if (dd < bd) { bd = dd; bv = v; } }
      return bv;
    };
    seq = V(4) * 64 + V(5);
    n = V(6) * 64 + V(7);
    sum = V(8) * 64 + V(9);
    if (n <= 0 || n > PAYLOAD) { lenBad = true; return false; }
    if (!peek && seq == lastSeq) { dup = true; return false; }
    vals = new int[n]; int s2 = 0;
    for (int i = 0; i < n; i++) { vals[i] = V(HEAD + i); s2 = (s2 + vals[i] * (((i + 1) % 7) + 1)) % 4096; }
    return s2 == sum;
  }
  static bool Fits(BitmapData d, double p, int w) {
    int[][] cal = Cal(d, p, w);
    if (cal == null) return false;
    int[] vals; int seq, n, sum; bool lb = false, dp = false;
    for (int m = 0; m <= 4; m++) if (Try(d, p, cal, m, true, out vals, out seq, out n, out sum, ref lb, ref dp)) return true;
    return false;
  }
  static double Guess(BitmapData d, int w) {
    int y = CAPH - 1, lim = Math.Min(w, 60);
    int[] p0 = Px(d, 0, y);
    if (p0[0] > 20 || Math.Abs(p0[1] - p0[0]) > 20 || Math.Abs(p0[2] - p0[0]) > 20) return 0;
    int x1 = -1, x2 = -1, x3 = -1;
    for (int x = 1; x < lim; x++) {
      int r = Px(d, x, y)[0];
      if (x1 < 0 && r >= 20) x1 = x;
      if (x2 < 0 && r >= 60) x2 = x;
      if (x3 < 0 && r >= 100) { x3 = x; break; }
    }
    if (x1 < 1 || x2 <= x1 || x3 <= x2) return 0;
    return (x1 + x2 + x3) / 6.0;
  }
  static double Find(BitmapData d, int w, bool full) {
    double g0 = Guess(d, w);
    if (g0 > 0 && Math.Ceiling(g0 + 0.8) * (HEAD + PAYLOAD) + 4 > w) { wantWide = true; return 0; }
    double a = 1.5, b = MAXP;
    if (g0 > 0) { a = Math.Max(1.5, g0 - 0.8); b = Math.Min(MAXP, g0 + 0.8); }
    else if (!full) return 0;
    for (double q = a; q <= b; q += 0.0025) {
      if (!Fits(d, q, w)) continue;
      double hi = q;
      while (hi + 0.0025 <= MAXP && Fits(d, hi + 0.0025, w)) hi += 0.0025;
      return Math.Round((q + hi) / 2, 4);
    }
    return 0;
  }
  static int Decode(BitmapData d, int[][] cal) {
    int[] tries = Mode == 0 ? new int[] { 0 } : new int[] { Mode, 0 };
    int[] vals = null; int seq = -1, n = 0, sum = 0, used = -1; bool lenBad = false, dup = false;
    for (int ti = 0; ti < tries.Length && used < 0; ti++) {
      int m = tries[ti];
      if (Try(d, pitch, cal, m, false, out vals, out seq, out n, out sum, ref lenBad, ref dup)) used = m;
      if (dup) { Status = "연결됨"; return 1; }
    }
    if (used < 0 && Mode == 0 && Packets == 0) {
      if (++FailStreak >= 15) {
        for (int m = 1; m <= 4 && used < 0; m++) {
          if (Try(d, pitch, cal, m, false, out vals, out seq, out n, out sum, ref lenBad, ref dup)) used = m;
          if (dup) { Status = "연결됨"; return 1; }
        }
      }
    }
    if (used < 0) { Status = lenBad ? "잘못된 길이" : "검산 틀림"; return -1; }
    if (used != Mode) { Mode = used; FailStreak = 0; }
    bool gap = lastSeq >= 0 && seq != (lastSeq + 1) % 4096;
    lastSeq = seq; Packets++;
    LastPacketTick = Environment.TickCount;
    Status = "연결됨";
    List<byte> bs = new List<byte>(n);
    int acc = 0, bits = 0;
    for (int i = 0; i < n; i++) {
      acc = (acc << 6) | vals[i]; bits += 6;
      if (bits >= 8) { bits -= 8; bs.Add((byte)((acc >> bits) & 0xFF)); }
    }
    if (gap) { Drops++; buf.Clear(); skipToNl = !(bs.Count >= 2 && bs[0] >= 65 && bs[0] <= 90 && (bs[1] == 9 || bs[1] == 10)); }
    foreach (byte b in bs) Feed(b);
    return 1;
  }
  static void Read(Bitmap bmp, int w, bool full) {
    BitmapData d = bmp.LockBits(new Rectangle(0, 0, bmp.Width, bmp.Height), ImageLockMode.ReadOnly, PixelFormat.Format32bppArgb);
    try {
      int[][] cal = Cal(d, pitch, w);
      if (cal != null && Decode(d, cal) > 0) { noSig = 0; return; }
      if (cal == null) Status = "신호 없음";
      noSig++;
      if (full) noSig = 1;
      double np = Find(d, w, full);
      if (np <= 0 || Math.Abs(np - pitch) < 0.001) return;
      pitch = np;
      cal = Cal(d, pitch, w);
      if (cal != null && Decode(d, cal) > 0) noSig = 0;
    } finally { bmp.UnlockBits(d); }
  }
  static void Feed(byte b) {
    if (b == 10) {
      if (!skipToNl && buf.Count > 0) Records.Enqueue(Encoding.UTF8.GetString(buf.ToArray()));
      buf.Clear(); skipToNl = false; return;
    }
    if (!skipToNl) { buf.Add(b); if (buf.Count > 65536) { buf.Clear(); skipToNl = true; } }
  }
}

public static class FTRText {
  static System.Drawing.Text.PrivateFontCollection pfc;
  static FontFamily fam;
  static FontStyle style = FontStyle.Regular;
  public static string Init(string path) {
    try {
      pfc = new System.Drawing.Text.PrivateFontCollection(); pfc.AddFontFile(path); fam = pfc.Families[0];
      style = fam.IsStyleAvailable(FontStyle.Bold) && !fam.IsStyleAvailable(FontStyle.Regular) ? FontStyle.Bold : (fam.IsStyleAvailable(FontStyle.Regular) ? FontStyle.Regular : FontStyle.Bold);
      return fam.Name;
    } catch (Exception e) { fam = new FontFamily("Malgun Gothic"); style = FontStyle.Bold; return "fallback: " + e.Message; }
  }
  struct Tok { public string t; public int c; public bool sp; }
  public static System.Windows.Media.Imaging.BitmapSource Render(string[] texts, int[] cols, float em, int maxW, float lineH, float sh, string tag, int tagCol, float tagEm) {
    if (maxW < 20) maxW = 20;
    Font f = new Font(fam, em, style, GraphicsUnit.Pixel);
    Font tf = tag != null ? new Font(fam, tagEm, style, GraphicsUnit.Pixel) : null;
    StringFormat sf = (StringFormat)StringFormat.GenericTypographic.Clone();
    sf.FormatFlags |= StringFormatFlags.MeasureTrailingSpaces | StringFormatFlags.NoWrap;
    List<Tok> toks = new List<Tok>();
    for (int i = 0; i < texts.Length; i++) {
      string t = texts[i] ?? ""; int k = 0;
      while (k < t.Length) {
        bool sp = t[k] == ' '; int j = k;
        while (j < t.Length && (t[j] == ' ') == sp) j++;
        Tok tk; tk.t = t.Substring(k, j - k); tk.c = cols[i]; tk.sp = sp; toks.Add(tk); k = j;
      }
    }
    using (Bitmap probe = new Bitmap(1, 1)) using (Graphics pg = Graphics.FromImage(probe)) {
      pg.TextRenderingHint = System.Drawing.Text.TextRenderingHint.AntiAliasGridFit;
      float x0 = 0;
      float tagW = 0;
      if (tf != null) { tagW = pg.MeasureString(tag, tf, PointF.Empty, sf).Width + tagEm * 0.9f; x0 = tagW + em * 0.35f; }
      List<List<KeyValuePair<float, Tok>>> lines = new List<List<KeyValuePair<float, Tok>>>();
      List<KeyValuePair<float, Tok>> cur = new List<KeyValuePair<float, Tok>>(); float x = x0;
      foreach (Tok tk0 in toks) {
        Tok tk = tk0;
        float w = pg.MeasureString(tk.t, f, PointF.Empty, sf).Width;
        if (!tk.sp && x + w > maxW && cur.Count > 0) { lines.Add(cur); cur = new List<KeyValuePair<float, Tok>>(); x = x0; }
        if (tk.sp && cur.Count == 0 && lines.Count > 0) continue;
        if (!tk.sp && w > maxW - x0) {
          string rest = tk.t;
          while (rest.Length > 0) {
            int n = rest.Length;
            while (n > 1 && x + pg.MeasureString(rest.Substring(0, n), f, PointF.Empty, sf).Width > maxW) n--;
            Tok p; p.t = rest.Substring(0, n); p.c = tk.c; p.sp = false;
            cur.Add(new KeyValuePair<float, Tok>(x, p)); x += pg.MeasureString(p.t, f, PointF.Empty, sf).Width;
            rest = rest.Substring(n);
            if (rest.Length > 0) { lines.Add(cur); cur = new List<KeyValuePair<float, Tok>>(); x = x0; }
          }
          continue;
        }
        cur.Add(new KeyValuePair<float, Tok>(x, tk)); x += w;
      }
      if (cur.Count > 0) lines.Add(cur);
      if (lines.Count == 0) lines.Add(new List<KeyValuePair<float, Tok>>());
      int H = (int)Math.Ceiling(lines.Count * lineH) + 2;
      float maxX = 0;
      foreach (var ln in lines) foreach (var kv in ln) { float e = kv.Key + pg.MeasureString(kv.Value.t, f, PointF.Empty, sf).Width; if (e > maxX) maxX = e; }
      int W = Math.Max(4, (int)Math.Ceiling(maxX + sh + 2));
      using (Bitmap bmp = new Bitmap(W, H, PixelFormat.Format32bppPArgb)) {
        using (Graphics g = Graphics.FromImage(bmp)) {
          g.Clear(Color.Transparent);
          g.TextRenderingHint = System.Drawing.Text.TextRenderingHint.AntiAliasGridFit;
          g.SmoothingMode = System.Drawing.Drawing2D.SmoothingMode.AntiAlias;
          float top = (lineH - f.GetHeight(g)) / 2f;
          if (tf != null) {
            float th = tf.GetHeight(g); float ty = top + (f.GetHeight(g) - th) / 2f;
            RectangleF r = new RectangleF(0, ty - 1, tagW, th + 2);
            using (var path = Round(r, Math.Min(r.Height / 2f, tagEm * 0.5f)))
            using (SolidBrush fb = new SolidBrush(Color.FromArgb(70, 200, 165, 90)))
            using (Pen pn = new Pen(Color.FromArgb(150, 225, 190, 110), 1f)) { g.FillPath(fb, path); g.DrawPath(pn, path); }
            using (SolidBrush tb = new SolidBrush(Color.FromArgb(tagCol))) g.DrawString(tag, tf, tb, tagEm * 0.45f, ty, sf);
          }
          using (SolidBrush shb = new SolidBrush(Color.FromArgb(235, 0, 0, 0))) {
            for (int li = 0; li < lines.Count; li++) foreach (var kv in lines[li]) if (!kv.Value.sp) g.DrawString(kv.Value.t, f, shb, kv.Key + sh, li * lineH + top + sh, sf);
          }
          for (int li = 0; li < lines.Count; li++) foreach (var kv in lines[li]) if (!kv.Value.sp) using (SolidBrush b = new SolidBrush(Color.FromArgb(kv.Value.c))) g.DrawString(kv.Value.t, f, b, kv.Key, li * lineH + top, sf);
        }
        BitmapData d = bmp.LockBits(new Rectangle(0, 0, W, H), ImageLockMode.ReadOnly, PixelFormat.Format32bppPArgb);
        try {
          var src = System.Windows.Media.Imaging.BitmapSource.Create(W, H, 96, 96, System.Windows.Media.PixelFormats.Pbgra32, null, d.Scan0, d.Stride * H, d.Stride);
          src.Freeze();
          return src;
        } finally { bmp.UnlockBits(d); f.Dispose(); if (tf != null) tf.Dispose(); }
      }
    }
  }
  static System.Drawing.Drawing2D.GraphicsPath Round(RectangleF r, float rad) {
    var p = new System.Drawing.Drawing2D.GraphicsPath(); float d = rad * 2;
    p.AddArc(r.X, r.Y, d, d, 180, 90); p.AddArc(r.Right - d, r.Y, d, d, 270, 90); p.AddArc(r.Right - d, r.Bottom - d, d, d, 0, 90); p.AddArc(r.X, r.Bottom - d, d, d, 90, 90); p.CloseFigure();
    return p;
  }
}

public static class FTRWeb {
  static TcpListener lis;
  static readonly ConcurrentDictionary<string, KeyValuePair<byte[], string>> map = new ConcurrentDictionary<string, KeyValuePair<byte[], string>>();
  public static int Port = 0;
  public static void Put(string p, byte[] b, string ct) { map[p] = new KeyValuePair<byte[], string>(b, ct); }
  public static void Drop(string p) { KeyValuePair<byte[], string> x; map.TryRemove(p, out x); }
  public static int Start(int basePort) {
    if (lis != null) return Port;
    for (int i = 0; i < 10 && lis == null; i++) {
      try { var l = new TcpListener(IPAddress.Loopback, basePort + i); l.Start(); lis = l; Port = basePort + i; } catch { }
    }
    if (lis == null) return 0;
    var l0 = lis;
    var th = new Thread(() => {
      while (true) {
        TcpClient c;
        try { c = l0.AcceptTcpClient(); } catch { return; }
        ThreadPool.QueueUserWorkItem(_ => Serve(c));
      }
    });
    th.IsBackground = true; th.Start();
    return Port;
  }
  public static void Stop() { try { if (lis != null) lis.Stop(); } catch { } lis = null; Port = 0; }
  static void Serve(TcpClient c) {
    try {
      using (c) {
        c.ReceiveTimeout = 3000; c.SendTimeout = 3000;
        var s = c.GetStream();
        var buf = new byte[4096]; int n = 0;
        while (n < buf.Length) {
          int r = s.Read(buf, n, buf.Length - n); if (r <= 0) break; n += r;
          if (Encoding.ASCII.GetString(buf, 0, n).Contains("\r\n\r\n")) break;
        }
        string head = Encoding.ASCII.GetString(buf, 0, n);
        string path = "/";
        int a = head.IndexOf(' '); if (a > 0) { int b = head.IndexOf(' ', a + 1); if (b > a) path = head.Substring(a + 1, b - a - 1); }
        int q = path.IndexOf('?'); if (q >= 0) path = path.Substring(0, q);
        KeyValuePair<byte[], string> x;
        byte[] body; string ct; string st = "200 OK";
        if (map.TryGetValue(path, out x)) { body = x.Key; ct = x.Value; }
        else { body = Encoding.ASCII.GetBytes("not found"); ct = "text/plain"; st = "404 Not Found"; }
        var hd = Encoding.ASCII.GetBytes("HTTP/1.1 " + st + "\r\nContent-Type: " + ct + "\r\nContent-Length: " + body.Length + "\r\nCache-Control: no-store\r\nAccess-Control-Allow-Origin: *\r\nConnection: close\r\n\r\n");
        s.Write(hd, 0, hd.Length); s.Write(body, 0, body.Length);
      }
    } catch { }
  }
}
