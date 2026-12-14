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
  public static string ProcOf(IntPtr h) { uint pid; GetWindowThreadProcessId(h, out pid); if (pid == 0) return ""; try { using (System.Diagnostics.Process p = System.Diagnostics.Process.GetProcessById((int)pid)) return p.ProcessName; } catch { return ""; } }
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
  public static int[] LastCal;
  public static int CalTick;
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
      if (cal != null) { LastCal = new int[] { cal[0][0], cal[0][1], cal[0][2], cal[1][0], cal[1][1], cal[1][2], cal[2][0], cal[2][1], cal[2][2], cal[3][0], cal[3][1], cal[3][2] }; CalTick = Environment.TickCount; }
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

namespace FTRD {
using System;
using System.Collections;
using System.Collections.Generic;
using System.Diagnostics;
using System.IO;
using System.Runtime.InteropServices;
using System.Text;
using System.Windows;
using System.Windows.Controls;
using System.Windows.Input;
using System.Windows.Media;
using System.Windows.Threading;
using Microsoft.Win32;

public class Chk { public string Sec, Name, Val, Fix, BtnText; public int S; public Action BtnAct; }

public static class Diag {
  public static Func<Hashtable> Info;
  public static Action<string> Log;
  public static Func<int> OcrEnState;
  public static Action OcrEnInstall;
  static readonly object lk = new object();
  static Dictionary<string, string> g = new Dictionary<string, string>();
  static DateTime gAt = DateTime.MinValue;
  static Window w;
  static StackPanel body;
  static DispatcherTimer ot;
  static List<Chk> last;
  const string S1 = "게임 화면 읽기", S2 = "게임 애드온", S3 = "번역 엔진 · PC";

  static void L(string s) { try { Action<string> a = Log; if (a != null) a(s); } catch { } }
  static Brush Br(string hex) { Brush b = (Brush)new BrushConverter().ConvertFromString(hex); b.Freeze(); return b; }

  public static void Game(string code) {
    Dictionary<string, string> d = new Dictionary<string, string>();
    foreach (string p in code.Split(';')) { int i = p.IndexOf('='); if (i > 0) d[p.Substring(0, i)] = p.Substring(i + 1); }
    lock (lk) { g = d; gAt = DateTime.Now; }
    string sh = code; int ai = sh.IndexOf(";a="); if (ai >= 0) sh = sh.Substring(0, ai);
    L("자가 진단 · 게임 정보 받음 · " + sh);
    if (w != null && w.IsVisible) Render();
  }

  public static string ChatAddon() {
    Dictionary<string, string> d; lock (lk) d = g;
    string cs = G(d, "c") ?? ""; string[] cp = cs.Split(',');
    return cp.Length > 1 && cp[1].Length > 0 ? cp[1] : "";
  }

  [StructLayout(LayoutKind.Sequential, Size = 72)] struct DPath { public uint sLo; public int sHi; public uint sId; public uint sMode; public uint sFlags; public uint tLo; public int tHi; public uint tId; }
  [StructLayout(LayoutKind.Sequential, Size = 64)] struct DMode { public uint t; }
  [StructLayout(LayoutKind.Sequential)] struct DAci { public uint type; public uint size; public uint lo; public int hi; public uint id; public uint val; public uint enc; public uint bits; }
  [DllImport("user32.dll")] static extern int GetDisplayConfigBufferSizes(uint f, out uint np, out uint nm);
  [DllImport("user32.dll")] static extern int QueryDisplayConfig(uint f, ref uint np, [Out] DPath[] p, ref uint nm, [Out] DMode[] m, IntPtr z);
  [DllImport("user32.dll")] static extern int DisplayConfigGetDeviceInfo(ref DAci a);
  [StructLayout(LayoutKind.Sequential)] struct MI { public int cb; public int l, t, r, b, wl, wt, wr, wb; public uint fl; }
  [DllImport("user32.dll")] static extern IntPtr MonitorFromWindow(IntPtr h, uint f);
  [DllImport("user32.dll")] static extern bool GetMonitorInfo(IntPtr m, ref MI i);
  [DllImport("user32.dll")] static extern short GetAsyncKeyState(int vk);
  [DllImport("user32.dll")] static extern bool IsIconic(IntPtr h);

  public static int Hdr() {
    try {
      uint np, nm;
      if (GetDisplayConfigBufferSizes(2, out np, out nm) != 0) return -1;
      DPath[] p = new DPath[np]; DMode[] m = new DMode[nm];
      if (QueryDisplayConfig(2, ref np, p, ref nm, m, IntPtr.Zero) != 0) return -1;
      int on = 0;
      for (int i = 0; i < np; i++) {
        DAci a = new DAci { type = 9, size = (uint)Marshal.SizeOf(typeof(DAci)), lo = p[i].tLo, hi = p[i].tHi, id = p[i].tId };
        if (DisplayConfigGetDeviceInfo(ref a) == 0 && (a.val & 2) != 0) on++;
      }
      return on;
    } catch { return -1; }
  }

  static int Primary(IntPtr wow) {
    try { MI i = new MI { cb = 40 }; if (!GetMonitorInfo(MonitorFromWindow(wow, 2), ref i)) return -1; return (i.fl & 1) != 0 ? 1 : 0; } catch { return -1; }
  }

  static string WinVer() {
    try {
      using (RegistryKey k = Registry.LocalMachine.OpenSubKey(@"SOFTWARE\Microsoft\Windows NT\CurrentVersion")) {
        string b = Convert.ToString(k.GetValue("CurrentBuild")), dv = Convert.ToString(k.GetValue("DisplayVersion"));
        int bn; int.TryParse(b, out bn);
        return (bn >= 22000 ? "Windows 11" : "Windows 10") + (dv.Length > 0 ? " " + dv : "") + " (" + b + ")";
      }
    } catch { return "Windows ?"; }
  }

  static string GpuName() {
    string first = "";
    try {
      using (RegistryKey c = Registry.LocalMachine.OpenSubKey(@"SYSTEM\CurrentControlSet\Control\Class\{4d36e968-e325-11ce-bfc1-08002be10318}")) {
        foreach (string sk in c.GetSubKeyNames()) {
          if (sk.Length != 4) continue;
          try {
            using (RegistryKey k = c.OpenSubKey(sk)) {
              string n = Convert.ToString(k.GetValue("DriverDesc"));
              if (n.Length == 0) continue;
              if (first.Length == 0) first = n;
              if (n.IndexOf("NVIDIA", StringComparison.OrdinalIgnoreCase) >= 0 || n.IndexOf("Radeon", StringComparison.OrdinalIgnoreCase) >= 0 || n.IndexOf("Arc", StringComparison.Ordinal) >= 0) return n;
            }
          } catch { }
        }
      }
    } catch { }
    return first.Length > 0 ? first : "?";
  }

  static string G(Dictionary<string, string> d, string k) { string v; return d.TryGetValue(k, out v) ? v : null; }
  static string H(Hashtable h, string k) { return h != null && h.ContainsKey(k) && h[k] != null ? h[k].ToString() : ""; }
  static Chk C(List<Chk> o, string sec, string name, int s, string val, string fix) { Chk c = new Chk { Sec = sec, Name = name, S = s, Val = val, Fix = fix }; o.Add(c); return c; }

  static Hashtable Inf() { try { Func<Hashtable> f = Info; return f != null ? f() : null; } catch (Exception e) { L("자가 진단 정보: " + e.Message); return null; } }

  public static List<Chk> Run(Hashtable inf) {
    List<Chk> o = new List<Chk>();
    IntPtr wow = FTR.FindWow();
    bool sigOk = FTR.Packets > 0 && FTR.SincePacket() < 15000;
    int[] cal = FTR.LastCal;
    if (wow == IntPtr.Zero) C(o, S1, "와우", 2, "꺼져 있음", "와우를 켜고 게임에 들어간 뒤 [다시 점검]을 눌러 주세요");
    else {
      if (sigOk) C(o, S1, "게임 신호", 0, "받는 중", null);
      else if (cal == null) C(o, S1, "게임 신호", 1, "안 들어옴", "번역기가 와우 화면 왼쪽 맨 아래의 얇은 색 점 줄을 못 찾고 있어요\n그 자리를 가리는 창·바를 치우고 와우에서 /reload 해 주세요");
      else C(o, S1, "게임 신호", 1, "색이 섞임", "색 점 줄은 보이는데 색이 바뀌어서 못 읽고 있어요\n와우 설정 → 접근성 → 색각 보정 모드 끄기 · 윈도우 야간 모드와 그래픽카드 색 보정(디지털 바이브런스 등)도 꺼 주세요");
      int hdr = Hdr();
      if (hdr < 0) C(o, S1, "윈도우 HDR", 2, "확인 불가", null);
      else if (hdr == 0) C(o, S1, "윈도우 HDR", 0, "꺼짐", null);
      else if (sigOk) C(o, S1, "윈도우 HDR", 0, "켜짐 · 읽기 정상", null);
      else C(o, S1, "윈도우 HDR", 1, "켜짐", "HDR 때문에 화면 색이 바뀌어서 번역기가 게임을 못 읽을 수 있어요\n윈도우 설정 → 시스템 → 디스플레이 → HDR 사용 끄기 · 끄고 나면 번역이 바로 다시 돼요");
      if (cal == null) C(o, S1, "화면 밝기 · 감마", 2, "확인 불가", null);
      else {
        int[] lv = { 0, 40, 80, 120 }; int dev = 0;
        for (int k = 0; k < 4; k++) { int a = (cal[k * 3] + cal[k * 3 + 1] + cal[k * 3 + 2]) / 3; dev = Math.Max(dev, Math.Abs(a - lv[k])); }
        if (dev <= 12) C(o, S1, "화면 밝기 · 감마", 0, "기본값", null);
        else if (sigOk) C(o, S1, "화면 밝기 · 감마", 0, "자동 보정 중", null);
        else C(o, S1, "화면 밝기 · 감마", 1, "많이 바뀜", "와우 설정 → 그래픽에서 밝기·대비·감마를 기본값으로 돌려 주세요");
      }
      int oe = 0; try { Func<int> f = OcrEnState; if (f != null) oe = f(); } catch { }
      if (oe == 1) C(o, S1, "영어 글자 인식", 0, "설치됨 · 한+영 같이 읽기", null);
      else if (oe == 3) C(o, S1, "영어 글자 인식", 2, "설치 중", null);
      else if (oe == 2 || oe == 5) { Chk ce = C(o, S1, "영어 글자 인식", 1, "없음", "전장 영어 채팅이 깨질 수 있어요 · 설치하면 크게 줄어요"); ce.BtnText = "설치"; ce.BtnAct = delegate { Action a = OcrEnInstall; if (a != null) a(); Render(); }; }
      bool framed = false; try { framed = FTR.Framed(wow); } catch { }
      int pm = Primary(wow);
      string mon = pm == 1 ? "주 모니터" : pm == 0 ? "보조 모니터" : "모니터 ?";
      if (framed) C(o, S1, "와우 화면 모드 · 모니터", 1, "창 모드 · " + mon, "창 모드에서는 화면 모서리의 신호가 가려져요\n와우 ESC → 설정 → 그래픽 → 디스플레이 모드를 '전체 화면(창 모드)'로 바꿔 주세요");
      else if (pm == 0 && !sigOk) C(o, S1, "와우 화면 모드 · 모니터", 1, "전체 화면(창 모드) · " + mon, "와우를 띄운 모니터를 윈도우 설정 → 디스플레이에서 '주 디스플레이로 만들기'로 바꿔 주세요");
      else C(o, S1, "와우 화면 모드 · 모니터", 0, "전체 화면(창 모드) · " + mon, null);
      if (!sigOk) {
        List<string> ov = new List<string>();
        foreach (string[] pn in new[] { new[] { "RTSS", "RivaTuner" }, new[] { "MSIAfterburner", "Afterburner" }, new[] { "Overwolf", "Overwolf" } }) {
          try { Process[] ps = Process.GetProcessesByName(pn[0]); if (ps.Length > 0) ov.Add(pn[1]); foreach (Process p in ps) p.Dispose(); } catch { }
        }
        if (ov.Count > 0) C(o, S1, "화면 위에 그리는 프로그램", 1, string.Join(", ", ov.ToArray()), "이 프로그램의 화면 표시(오버레이)가 신호 자리를 덮을 수 있어요 · 잠깐 끄고 확인해 주세요");
      }
    }

    Dictionary<string, string> d; DateTime at;
    lock (lk) { d = g; at = gAt; }
    if (at == DateTime.MinValue) C(o, S2, "번역기 애드온", 2, "정보 없음", "와우를 완전히 껐다 켠 뒤 /낭만진단 을 입력하면 들어와요 (/reload 로는 새 파일이 안 읽혀요)");
    else {
      C(o, S2, "번역기 애드온", 0, "켜짐 · 버전 " + (G(d, "v") ?? "?") + " · " + at.ToString("HH:mm") + " 받음", null);
      string cv = G(d, "cv");
      if (!string.IsNullOrEmpty(cv) && sigOk) C(o, S2, "화면 왼쪽 아래 가림", 0, "겹친 창 있음 · 신호 정상", null);
      else if (!string.IsNullOrEmpty(cv)) C(o, S2, "화면 왼쪽 아래 가림", 1, cv, "'" + cv + "' 창이 화면 왼쪽 맨 아래를 덮고 있어요\n그 창을 조금 위로 옮겨 주세요");
      else C(o, S2, "화면 왼쪽 아래 가림", 0, "없음", null);
      string cs = G(d, "c") ?? "", ov2 = G(d, "o");
      string[] cp = cs.Split(',');
      bool vis = cp[0] == "1"; string nm = cp.Length > 1 && cp[1].Length > 0 ? cp[1] : null;
      if (ov2 == "0") C(o, S2, "기본 대화창 · 전장 읽기", 1, (nm ?? "다른 애드온") + " · 자리 없음", (nm != null ? nm + "이(가)" : "다른 애드온이") + " 와우 기본 대화창을 숨겨서 전장 대화를 읽을 자리를 못 찾고 있어요\n[문의용 복사]로 보내 주시면 이 애드온에 맞춰 고쳐 드려요");
      else if (vis) C(o, S2, "기본 대화창 · 전장 읽기", 0, nm != null ? nm + " · 보임" : "보임", null);
      else C(o, S2, "기본 대화창 · 전장 읽기", 0, (nm ?? "다른") + " 대화창 사용" + (ov2 == "1" ? " · 자리 찾음" : ""), null);
      string sc = G(d, "s");
      if (!string.IsNullOrEmpty(sc)) C(o, S2, "UI 배율", 1, sc, "ElvUI의 UI 배율이 해상도와 안 맞아요 · ElvUI 설정에서 UI 배율을 해상도에 맞게(자동) 바꿔 주세요");
      else C(o, S2, "UI 배율", 0, "해상도에 맞음", null);
    }

    string bWhy = H(inf, "bgWhy");
    string bErr = H(inf, "bgErr"), bOn = H(inf, "bgOn"), bRun = H(inf, "bgRun"), bR = H(inf, "bgR"), bS = H(inf, "bgS"), bL = H(inf, "bgL");
    if (bErr == "none") C(o, S2, "전장 글자 읽기", 1, "윈도우 글자 인식 없음", "윈도우에 글자 인식(OCR) 기능이 없어서 전장 대화를 못 읽어요\n윈도우 설정 → 시간 및 언어 → 언어 및 지역 → 한국어 옆 ··· → 언어 옵션 → 광학 문자 인식 설치");
    else if (bErr.Length > 0) C(o, S2, "전장 글자 읽기", 1, "오류", bErr);
    else if (bOn == "True" && bRun == "True" && bR == "0") C(o, S2, "전장 글자 읽기", 1, "읽은 줄 없음" + (bWhy.Length > 0 ? " · " + bWhy : ""), "전장 안인데 대화창 글자를 하나도 못 읽고 있어요\n대화창 글꼴을 바꾸는 애드온을 끄거나 대화창 글씨를 조금 키워 보세요 · [문의용 복사]로 보내 주시면 확인해 드려요");
    else if (bOn == "True" || (bR.Length > 0 && bR != "0")) C(o, S2, "전장 글자 읽기", 0, "최근 5분 " + bR + "줄 읽음 · " + bS + "줄 번역" + (bL.Length > 0 ? " · 마지막: " + bL : ""), null);
    string eng = H(inf, "eng"), et = H(inf, "engTxt");
    if (eng == "ok") C(o, S3, "번역 엔진", 0, et.Length > 0 ? et : "켜짐", null);
    else if (eng == "key") C(o, S3, "번역 엔진", 1, "AI 키 없음", "톱니 → 외부 API 번역에서 AI 키를 등록해 주세요");
    else if (eng == "broken" || eng == "nomodel") C(o, S3, "번역 엔진", 1, et, "설치 파일을 다시 실행해 주세요 · 백신이 파일을 지웠다면 백신 격리함에서 먼저 복원해 주세요");
    else C(o, S3, "번역 엔진", 2, et.Length > 0 ? et : "확인 중", null);
    double vu, vt;
    if (double.TryParse(H(inf, "vramU"), System.Globalization.NumberStyles.Float, System.Globalization.CultureInfo.InvariantCulture, out vu) && double.TryParse(H(inf, "vramT"), System.Globalization.NumberStyles.Float, System.Globalization.CultureInfo.InvariantCulture, out vt) && vt > 0) {
      string vv = vu.ToString("0.0") + " / " + vt.ToString("0") + "GB";
      int ms; int.TryParse(H(inf, "ms"), out ms);
      if (vu / vt > 0.97 && ms > 3000) C(o, S3, "그래픽 메모리", 1, vv, "그래픽 메모리가 꽉 차서 번역이 느려요 · 다른 게임·영상 프로그램을 끄면 빨라져요");
      else C(o, S3, "그래픽 메모리", 0, vv, null);
    } else C(o, S3, "그래픽 메모리", 2, "확인 불가", null);
    string miss = H(inf, "miss");
    if (miss.Length > 0) C(o, S3, "번역기 파일 (백신 격리)", 1, miss + " 없음", "백신이 번역기 파일을 격리했을 수 있어요 · 백신 격리함에서 복원하거나 설치 파일을 다시 실행해 주세요");
    else C(o, S3, "번역기 파일 (백신 격리)", 0, "이상 없음", null);
    string dd = H(inf, "dict");
    C(o, S3, "번역 사전", 0, dd.Length > 0 ? dd : "기본", null);
    return o;
  }

  static string CopyText(List<Chk> o, Hashtable inf) {
    StringBuilder b = new StringBuilder();
    b.Append("[낭만 진단] ").Append(H(inf, "ver")).Append(" · ").Append(H(inf, "id")).Append(" · ").Append(H(inf, "tier")).Append(" · ").Append(WinVer()).Append(" · ").Append(GpuName()).Append("\n");
    foreach (Chk c in o) b.Append(c.S == 1 ? "⚠ " : c.S == 0 ? "✓ " : "- ").Append(c.Name).Append(": ").Append(c.Val).Append("\n");
    Dictionary<string, string> d; DateTime at;
    lock (lk) { d = g; at = gAt; }
    if (at != DateTime.MinValue) {
      List<string> kv = new List<string>();
      foreach (KeyValuePair<string, string> p in d) if (p.Key != "a") kv.Add(p.Key + "=" + p.Value);
      b.Append("게임: ").Append(string.Join(";", kv.ToArray())).Append(" (").Append(at.ToString("HH:mm")).Append(")\n");
      string a = G(d, "a");
      if (!string.IsNullOrEmpty(a)) b.Append("애드온: ").Append(a.Replace(",", ", ")).Append("\n");
    }
    List<string> er = new List<string>();
    string ee = H(inf, "err"); if (ee.Length > 0) er.Add(ee);
    if (FTR.Drops > 0) er.Add("신호 끊김 " + FTR.Drops + "/" + FTR.Packets);
    string ms = H(inf, "ms"); if (ms.Length > 0 && ms != "0") er.Add("번역 " + ms + "ms");
    b.Append("최근: ").Append(er.Count > 0 ? string.Join(" · ", er.ToArray()) : "없음");
    string lg = H(inf, "logs"); if (lg.Length > 0) b.Append("\n기록:\n").Append(lg);
    return b.ToString();
  }

  static TextBlock T(string s, double z, string col, bool bold) {
    return new TextBlock { Text = s, FontSize = z, Foreground = Br(col), FontFamily = new FontFamily("Malgun Gothic"), FontWeight = bold ? FontWeights.Bold : FontWeights.Normal, VerticalAlignment = VerticalAlignment.Center };
  }

  static Border Btn(string label, bool warm, Action a) {
    Border b = new Border { CornerRadius = new CornerRadius(6), Padding = new Thickness(16, 7, 16, 8), Margin = new Thickness(8, 0, 0, 0), Cursor = Cursors.Hand, Background = Br(warm ? "#FFE0B95A" : "#FF24262B"), BorderBrush = Br(warm ? "#FFE0B95A" : "#33E8C76A"), BorderThickness = new Thickness(1) };
    b.Child = T(label, 12.5, warm ? "#FF141414" : "#FFF3E2B3", warm);
    b.MouseLeftButtonDown += delegate(object s, MouseButtonEventArgs e) { e.Handled = true; };
    b.MouseLeftButtonUp += delegate(object s, MouseButtonEventArgs e) { e.Handled = true; try { a(); } catch (Exception ex) { L("자가 진단 버튼: " + ex.Message); } };
    return b;
  }

  static UIElement Row(string icon, string icol, string name, string val) {
    Grid r = new Grid { Margin = new Thickness(0, 4, 0, 4) };
    r.ColumnDefinitions.Add(new ColumnDefinition { Width = new GridLength(24) });
    r.ColumnDefinitions.Add(new ColumnDefinition { Width = GridLength.Auto });
    r.ColumnDefinitions.Add(new ColumnDefinition { Width = new GridLength(1, GridUnitType.Star) });
    r.Children.Add(T(icon, 13, icol, true));
    TextBlock n = T(name, 13, "#FFF3E2B3", false); Grid.SetColumn(n, 1); r.Children.Add(n);
    TextBlock v = T(val, 12, "#FFB8A57A", false); v.HorizontalAlignment = HorizontalAlignment.Right; v.TextAlignment = TextAlignment.Right; v.TextTrimming = TextTrimming.CharacterEllipsis; v.Margin = new Thickness(12, 0, 0, 0); v.ToolTip = val; Grid.SetColumn(v, 2); r.Children.Add(v);
    return r;
  }

  static void Render() {
    if (w == null) return;
    Hashtable inf = Inf();
    List<Chk> o = Run(inf); last = o;
    body.Children.Clear();
    int bad = 0, ok = 0; foreach (Chk c in o) { if (c.S == 1) bad++; else if (c.S == 0) ok++; }
    Grid hd = new Grid { Margin = new Thickness(0, 0, 0, 12) };
    hd.ColumnDefinitions.Add(new ColumnDefinition { Width = GridLength.Auto });
    hd.ColumnDefinitions.Add(new ColumnDefinition { Width = new GridLength(1, GridUnitType.Star) });
    hd.ColumnDefinitions.Add(new ColumnDefinition { Width = GridLength.Auto });
    hd.Children.Add(T("자가 진단", 17, "#FFF3E2B3", true));
    string id = H(inf, "id");
    TextBlock meta = T(H(inf, "ver") + (id.Length > 0 ? " · " + id : "") + " · " + DateTime.Now.ToString("HH:mm") + " 점검", 11, "#FF8C7A52", false);
    meta.HorizontalAlignment = HorizontalAlignment.Right; meta.Margin = new Thickness(12, 2, 10, 0); Grid.SetColumn(meta, 1); hd.Children.Add(meta);
    TextBlock x = T("✕", 13, "#FF8C7A52", false); x.Cursor = Cursors.Hand; x.MouseLeftButtonUp += delegate { Close(); }; Grid.SetColumn(x, 2); hd.Children.Add(x);
    body.Children.Add(hd);
    Border bn = new Border { CornerRadius = new CornerRadius(6), Padding = new Thickness(12, 8, 12, 9), Margin = new Thickness(0, 0, 0, 6), Background = Br(bad > 0 ? "#FF3A2A17" : "#FF1C3322") };
    bn.Child = T(bad > 0 ? "⚠ 고칠 것 " + bad + "개 · 나머지 " + ok + "개 정상" : "✓ 모두 정상이에요 (" + ok + "개 점검)", 13.5, bad > 0 ? "#FFF0B060" : "#FF7FD18B", false);
    body.Children.Add(bn);
    foreach (string sec in new[] { S1, S2, S3 }) {
      List<Chk> cs = new List<Chk>(); bool unk = false;
      foreach (Chk c in o) if (c.Sec == sec) { cs.Add(c); if (c.S == 2) unk = true; }
      if (cs.Count == 0) continue;
      body.Children.Add(new TextBlock { Text = sec, FontSize = 11.5, FontWeight = FontWeights.Bold, Foreground = Br("#FF8C7A52"), FontFamily = new FontFamily("Malgun Gothic"), Margin = new Thickness(0, 12, 0, 2) });
      if (bad == 0 && !unk) { body.Children.Add(Row("✓", "#FF7FD18B", sec == S1 ? "화면 색 · HDR · 모니터 · 영어 인식" : sec == S2 ? "번역기 애드온 · 가림 · 대화창 · UI 배율" : "엔진 · 그래픽 메모리 · 파일 · 사전", "정상")); continue; }
      foreach (Chk c in cs) {
        body.Children.Add(Row(c.S == 1 ? "⚠" : c.S == 0 ? "✓" : "–", c.S == 1 ? "#FFF0B060" : c.S == 0 ? "#FF7FD18B" : "#FF6E6A60", c.Name, c.Val));
        if (c.Fix != null && c.S != 0) {
          Border fx = new Border { Background = Br("#FF1F1A13"), BorderBrush = Br(c.S == 1 ? "#FFE0B95A" : "#FF5A5246"), BorderThickness = new Thickness(3, 0, 0, 0), Padding = new Thickness(12, 7, 12, 8), Margin = new Thickness(24, 2, 0, 6) };
          TextBlock ft = T(c.Fix, 12, "#FFE6D3A8", false); ft.TextWrapping = TextWrapping.Wrap; ft.LineHeight = 19;
          if (c.BtnAct != null) {
            StackPanel fp = new StackPanel(); fp.Children.Add(ft);
            Border fb = Btn(c.BtnText ?? "설치", true, c.BtnAct); fb.HorizontalAlignment = HorizontalAlignment.Left; fb.Margin = new Thickness(0, 8, 0, 0);
            fp.Children.Add(fb); fx.Child = fp;
          } else fx.Child = ft;
          body.Children.Add(fx);
        }
      }
    }
    StackPanel bt = new StackPanel { Orientation = Orientation.Horizontal, HorizontalAlignment = HorizontalAlignment.Right, Margin = new Thickness(0, 16, 0, 0) };
    bt.Children.Add(Btn("다시 점검", false, delegate { Render(); }));
    Border cb = null;
    cb = Btn("문의용 복사", true, delegate {
      TextBlock ct = cb.Child as TextBlock;
      try { Clipboard.SetText(CopyText(last ?? Run(Inf()), Inf())); if (ct != null) ct.Text = "복사했어요 · Ctrl+V"; }
      catch (Exception ex) { L("진단 복사: " + ex.Message); if (ct != null) ct.Text = "복사 실패 · 다시 눌러 주세요"; }
      DispatcherTimer t0 = new DispatcherTimer { Interval = TimeSpan.FromSeconds(2.5) };
      t0.Tick += delegate { t0.Stop(); if (ct != null) ct.Text = "문의용 복사"; };
      t0.Start();
    });
    bt.Children.Add(cb);
    body.Children.Add(bt);
  }

  static void Close() {
    if (ot != null) { ot.Stop(); ot = null; }
    if (w != null) { try { w.Close(); } catch { } w = null; }
  }

  public static void Open() {
    if (w != null) { Render(); try { w.Activate(); } catch { } return; }
    w = new Window { WindowStyle = WindowStyle.None, AllowsTransparency = true, Background = Brushes.Transparent, Topmost = true, ShowInTaskbar = true, ResizeMode = ResizeMode.NoResize, SizeToContent = SizeToContent.Height, Width = 470, WindowStartupLocation = WindowStartupLocation.CenterScreen, Title = "자가 진단", UseLayoutRounding = true, SnapsToDevicePixels = true };
    try { string ico = Path.Combine(Environment.GetFolderPath(Environment.SpecialFolder.LocalApplicationData), @"Programs\NangmanTranslator\app.ico"); if (File.Exists(ico)) w.Icon = System.Windows.Media.Imaging.BitmapFrame.Create(new Uri(ico)); } catch { }
    Border bd = new Border { Background = Br("#F714151A"), BorderBrush = Br("#596E5A35"), BorderThickness = new Thickness(1), CornerRadius = new CornerRadius(10), Padding = new Thickness(22, 18, 22, 18), Margin = new Thickness(8), Effect = new System.Windows.Media.Effects.DropShadowEffect { BlurRadius = 12, ShadowDepth = 2, Opacity = 0.5, Color = Colors.Black } };
    body = new StackPanel(); bd.Child = body; w.Content = bd;
    int[] arm = null;
    bd.MouseLeftButtonDown += delegate { arm = FTR.Cursor(); };
    bd.MouseLeftButtonUp += delegate { arm = null; };
    bd.MouseMove += delegate(object s, MouseEventArgs e) {
      if (arm == null) return;
      if (e.LeftButton != MouseButtonState.Pressed) { arm = null; return; }
      int[] c = FTR.Cursor();
      if (Math.Abs(c[0] - arm[0]) + Math.Abs(c[1] - arm[1]) < 5) return;
      arm = null;
      try { w.DragMove(); } catch { }
    };
    w.KeyDown += delegate(object s, KeyEventArgs e) { if (e.Key == Key.Escape) Close(); };
    w.Closed += delegate { if (ot != null) { ot.Stop(); ot = null; } w = null; };
    Render();
    try { Mouse.Capture(null); } catch { }
    w.Show(); try { w.Activate(); } catch { }
    bool wasDown = true;
    ot = new DispatcherTimer { Interval = TimeSpan.FromMilliseconds(60) };
    ot.Tick += delegate {
      if (w == null) return;
      bool down = (GetAsyncKeyState(1) & 0x8000) != 0 || (GetAsyncKeyState(2) & 0x8000) != 0;
      if (down && !wasDown) {
        int[] c = FTR.Cursor();
        try { Point pt = bd.PointFromScreen(new Point(c[0], c[1])); if (pt.X < 0 || pt.Y < 0 || pt.X > bd.ActualWidth || pt.Y > bd.ActualHeight) Close(); } catch { }
      }
      wasDown = down;
    };
    ot.Start();
  }

  static int fgMs, lastT = Environment.TickCount, hdrAt = -100000, hdrV = -1;
  static bool everSig;

  public static string[] Note() {
    int now = Environment.TickCount, dt = now - lastT; lastT = now;
    if (dt < 0 || dt > 5000) dt = 0;
    IntPtr wow = FTR.FindWow();
    if (wow == IntPtr.Zero) { fgMs = 0; return null; }
    bool fg = FTR.Foreground() == wow && !IsIconic(wow);
    bool sig = FTR.SincePacket() < 3000;
    if (sig) { everSig = true; fgMs = 0; }
    else if (fg) fgMs += dt;
    else fgMs = 0;
    if (sig || fgMs < (everSig ? 30000 : 180000)) return null;
    bool pat = FTR.LastCal != null && unchecked(now - FTR.CalTick) < 3000;
    if (pat) {
      if (now - hdrAt > 10000) { hdrAt = now; hdrV = Hdr(); }
      if (hdrV > 0) return new[] { "sig:hdr", "윈도우 HDR이 켜져 있어요", "HDR 때문에 화면 색이 바뀌어서 번역기가 게임을 못 읽고 있어요\n윈도우 설정 → 디스플레이 → HDR 끄기" };
      return new[] { "sig:color", "게임 화면 색이 바뀌어 있어요", "색각 보정·야간 모드·그래픽카드 색 보정 때문에\n번역기가 게임을 못 읽고 있어요" };
    }
    bool framed = false; try { framed = FTR.Framed(wow); } catch { }
    if (framed) return new[] { "sig:win", "와우가 창 모드예요", "창 모드에서는 화면 모서리 신호가 가려져요\n디스플레이 모드를 '전체 화면(창 모드)'로 바꿔 주세요" };
    return new[] { "sig:none", "게임 신호가 안 들어와요", "화면 왼쪽 맨 아래를 가리는 창·바가 있는지 봐 주세요" };
  }
}
}
