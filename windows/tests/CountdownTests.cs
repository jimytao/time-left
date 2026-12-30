using System;
using TimeLeft;

static class CountdownTests
{
    static int failed;

    static void Eq(string name, object expected, object actual)
    {
        bool ok = Equals(expected, actual);
        if (!ok) failed++;
        Console.WriteLine((ok ? "ok    " : "FAIL  ") + name + (ok ? "" : "  expected=" + expected + " actual=" + actual));
    }

    static string Left(string now, string reset, string target)
    {
        int r, t;
        Countdown.TryParseTime(reset, out r);
        Countdown.TryParseTime(target, out t);
        DateTime n = DateTime.Parse(now), start, end;
        Countdown.GetDay(n, r, t, out start, out end);
        TimeSpan left = Countdown.Remaining(n, end);
        return (left < TimeSpan.Zero ? "-" : "") + Countdown.Text(left, true);
    }

    static string Parse(string s)
    {
        int m;
        return Countdown.TryParseTime(s, out m) ? Countdown.FormatTime(m) : "invalid";
    }

    static string Box(RECT r) { return r.Left + "," + r.Top + " " + r.Width + "x" + r.Height; }

    static int Main()
    {
        Eq("afternoon", "9h 30m 00s", Left("2026-06-10 14:00:00", "0:00", "23:30"));
        Eq("just after midnight starts a new day", "23h 29m 59s", Left("2026-06-10 00:00:01", "0:00", "23:30"));
        Eq("last minute", "30s", Left("2026-06-10 23:29:30", "0:00", "23:30"));
        Eq("exactly on target", "0s", Left("2026-06-10 23:30:00", "0:00", "23:30"));
        Eq("overtime until midnight", "-15m 00s", Left("2026-06-10 23:45:00", "0:00", "23:30"));
        Eq("midnight target counts to end of day", "1h 50m 00s", Left("2026-06-10 22:10:00", "0:00", "0:00"));
        Eq("midnight target at midnight is a full day", "24h 00m 00s", Left("2026-06-10 00:00:00", "0:00", "0:00"));
        Eq("1am target with 5am reset, evening", "3h 00m 00s", Left("2026-06-10 22:00:00", "5:00", "1:00"));
        Eq("1am target with 5am reset, after midnight", "30m 00s", Left("2026-06-11 00:30:00", "5:00", "1:00"));
        Eq("1am target with 5am reset, overtime", "-1h 00m 00s", Left("2026-06-11 02:00:00", "5:00", "1:00"));

        DateTime day = DateTime.Parse("2026-06-10");
        Eq("6pm is coming at 5:59pm", true, Countdown.IsComing(day.AddMinutes(1079), 0, 1080));
        Eq("6pm has passed at 6pm", false, Countdown.IsComing(day.AddMinutes(1080), 0, 1080));
        Eq("6pm has passed just before midnight", false, Countdown.IsComing(day.AddMinutes(1439), 0, 1080));
        Eq("6pm is back at midnight", true, Countdown.IsComing(day.AddDays(1), 0, 1080));
        Eq("1am with 5am reset is coming in the evening", true, Countdown.IsComing(day.AddHours(22), 300, 60));
        Eq("1am with 5am reset has passed at 2am", false, Countdown.IsComing(day.AddHours(2), 300, 60));

        Eq("minutes only when seconds are off", "5h 03m", Countdown.Text(new TimeSpan(5, 3, 59), false));
        Eq("seconds appear in the last minute", "59s", Countdown.Text(new TimeSpan(0, 0, 59), false));
        Eq("no zero hours", "47m", Countdown.Text(new TimeSpan(0, 47, 10), false));

        Eq("parse 23:30", "23:30", Parse("23:30"));
        Eq("parse full-width colon", "23:30", Parse("23\uFF1A30"));
        Eq("parse 2330", "23:30", Parse("2330"));
        Eq("parse 9:05", "09:05", Parse(" 9:05 "));
        Eq("parse 24:00", "00:00", Parse("24:00"));
        foreach (string bad in new[] { "", "7", "25:00", "24:01", "12:60", "12:5", "ab:cd", "-1:30" })
            Eq("reject '" + bad + "'", "invalid", Parse(bad));

        DateTime s = DateTime.Parse("2026-06-10 00:00"), e = DateTime.Parse("2026-06-11 00:00");
        Eq("half the day left", 0.5, Countdown.Fraction(s.AddHours(12), s, e));
        Eq("nothing left when over", 0.0, Countdown.Fraction(e.AddMinutes(5), s, e));

        RECT screen = RECT.Of(0, 0, 2880, 1800), box = RECT.Of(1000, 500, 400, 200);
        Eq("move", "900,650 400x200", Box(DragMath.Move(box, -100, 150, screen, 20)));
        Eq("snap to top-right corner", "2480,0 400x200", Box(DragMath.Move(box, 1470, -490, screen, 20)));
        Eq("corner resize keeps proportions", "1000,500 600x300", Box(DragMath.Resize(box, 1, 1, 200, 0, 140, 44)));
        Eq("top-left resize pins bottom-right", "1200,600 200x100", Box(DragMath.Resize(box, -1, -1, 200, 100, 140, 44)));
        Eq("edge resize changes one side", "1000,500 400x250", Box(DragMath.Resize(box, 0, 1, 90, 50, 140, 44)));
        Eq("corner resize stops at minimum", "1000,500 140x70", Box(DragMath.Resize(box, 1, 1, -999, -999, 140, 44)));
        Eq("left edge stops at minimum", "1260,500 140x200", Box(DragMath.Resize(box, -1, 0, 999, 0, 140, 44)));
        RECT top = RECT.Of(2285, 0, 595, 287), low = RECT.Of(100, 1500, 595, 287);
        Eq("one row less, at the top", "2285,0 595x230", Box(DragMath.Scale(top, 1, 0.8, screen)));
        Eq("one row less, at the bottom", "100,1557 595x230", Box(DragMath.Scale(low, 1, 0.8, screen)));
        RECT later = top;
        for (int i = 0; i < 365; i++) later = DragMath.Scale(DragMath.Scale(later, 1, 0.8137, screen), 1, 1 / 0.8137, screen);
        Eq("no drift when a row leaves and returns daily", true, Math.Abs(later.Height - top.Height) <= 1 && later.Top == top.Top);
        Eq("dropped off screen comes back", "2480,1600 400x200", Box(DragMath.Keep(RECT.Of(2800, 1790, 400, 200), screen)));

        Console.WriteLine(failed == 0 ? "ALL PASSED" : failed + " FAILED");
        return failed == 0 ? 0 : 1;
    }
}
