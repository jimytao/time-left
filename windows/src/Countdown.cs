using System;
using System.Collections.Generic;

namespace TimeLeft
{
    public struct TimePart
    {
        public string Number;
        public string Unit;
        public TimePart(string number, string unit) { Number = number; Unit = unit; }
    }

    /// <summary>Pure time arithmetic, no UI.</summary>
    public static class Countdown
    {
        /// <summary>
        /// Finds when the current "day" started and when its target falls.
        /// If target and reset are the same time (e.g. both 0:00), the target is the end of the day, 24 hours later.
        /// </summary>
        public static void GetDay(DateTime now, int resetMinutes, int targetMinutes,
                                  out DateTime start, out DateTime target)
        {
            start = now.Date.AddMinutes(resetMinutes);
            if (start > now) start = start.AddDays(-1);
            target = start.Date.AddMinutes(targetMinutes);
            if (target <= start) target = target.AddDays(1);
        }

        /// <summary>Real elapsed time, correct across daylight saving changes. Negative once the target has passed.</summary>
        public static TimeSpan Remaining(DateTime now, DateTime target)
        {
            return target.ToUniversalTime() - now.ToUniversalTime();
        }

        /// <summary>False once a time has passed, until the next day starts.</summary>
        public static bool IsComing(DateTime now, int resetMinutes, int minutes)
        {
            DateTime start, target;
            GetDay(now, resetMinutes, minutes, out start, out target);
            return Remaining(now, target) > TimeSpan.Zero;
        }

        /// <summary>Share of the day that is left, 0 to 1.</summary>
        public static double Fraction(DateTime now, DateTime start, DateTime target)
        {
            double total = Remaining(start, target).TotalSeconds;
            if (total <= 0) return 0;
            return Math.Max(0, Math.Min(1, Remaining(now, target).TotalSeconds / total));
        }

        public static List<TimePart> Split(TimeSpan span, bool withSeconds)
        {
            long total = (long)Math.Floor(Math.Abs(span.TotalSeconds));
            long h = total / 3600, m = total / 60 % 60, s = total % 60;
            var parts = new List<TimePart>();
            if (h > 0) parts.Add(new TimePart(h.ToString(), "h"));
            if (total >= 60) parts.Add(new TimePart(h > 0 ? m.ToString("00") : m.ToString(), "m"));
            if (withSeconds || total < 60)
                parts.Add(new TimePart(total >= 60 ? s.ToString("00") : s.ToString(), "s"));
            return parts;
        }

        public static string Text(TimeSpan span, bool withSeconds)
        {
            string text = "";
            foreach (TimePart p in Split(span, withSeconds)) text += (text.Length > 0 ? " " : "") + p.Number + p.Unit;
            return text;
        }

        /// <summary>Accepts 23:30 (also with a full-width colon), 2330, 9:05 and 24:00.</summary>
        public static bool TryParseTime(string input, out int minutes)
        {
            minutes = 0;
            if (input == null) return false;
            string t = input.Trim().Replace('\uFF1A', ':').Replace('.', ':');
            string hs, ms;
            int colon = t.IndexOf(':');
            if (colon >= 0) { hs = t.Substring(0, colon); ms = t.Substring(colon + 1); }
            else if (t.Length == 3 || t.Length == 4) { hs = t.Substring(0, t.Length - 2); ms = t.Substring(t.Length - 2); }
            else return false;
            if (ms.Length != 2) return false;

            int h, m;
            var digits = System.Globalization.NumberStyles.None;
            var inv = System.Globalization.CultureInfo.InvariantCulture;
            if (!int.TryParse(hs, digits, inv, out h) || !int.TryParse(ms, digits, inv, out m)) return false;
            if (m > 59 || h > 24 || (h == 24 && m != 0)) return false;
            minutes = (h % 24) * 60 + m;
            return true;
        }

        public static string FormatTime(int minutes)
        {
            return (minutes / 60).ToString("00") + ":" + (minutes % 60).ToString("00");
        }
    }
}
