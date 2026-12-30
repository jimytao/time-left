using System;
using System.Collections.Generic;
using System.IO;
using System.Runtime.Serialization;
using System.Runtime.Serialization.Json;
using System.Text;

namespace TimeLeft
{
    [DataContract]
    public class TimePoint
    {
        [DataMember] public string Name = "";
        [DataMember] public int Minutes;
        [DataMember] public bool Enabled = true;
    }

    [DataContract]
    public class AppSettings
    {
        [DataMember] public string TargetName;
        [DataMember] public int TargetMinutes;
        [DataMember] public int ResetMinutes;
        [DataMember] public List<TimePoint> Extras;

        [DataMember] public bool ShowSeconds;
        [DataMember] public bool ShowLabel;
        [DataMember] public bool ShowClock;
        [DataMember] public bool ShowBar;
        [DataMember] public bool ColorAlert;
        [DataMember] public bool LightTheme;
        [DataMember] public double BackgroundOpacity;

        [DataMember] public bool OnTop;
        [DataMember] public bool Locked;
        [DataMember] public bool FadeOnHover;

        // Physical pixels. Width 0 means the widget has never been placed.
        [DataMember] public int X;
        [DataMember] public int Y;
        [DataMember] public int Width;
        [DataMember] public int Height;
        // Size of the content that Width and Height were saved for, in WPF units. 0 in files from before 1.1.1.
        [DataMember] public double ContentWidth;
        [DataMember] public double ContentHeight;

        public AppSettings() { SetDefaults(); }

        [OnDeserializing]
        void OnDeserializing(StreamingContext c) { SetDefaults(); }

        [OnDeserialized]
        void OnDeserialized(StreamingContext c)
        {
            if (TargetName == null) TargetName = "";
            if (Extras == null) Extras = new List<TimePoint>();
            Extras.RemoveAll(delegate(TimePoint p) { return p == null; });
            foreach (TimePoint p in Extras)
            {
                if (p.Name == null) p.Name = "";
                p.Minutes = ClampMinutes(p.Minutes);
            }
            TargetMinutes = ClampMinutes(TargetMinutes);
            ResetMinutes = ClampMinutes(ResetMinutes);
            BackgroundOpacity = Math.Max(0, Math.Min(1, BackgroundOpacity));
        }

        static int ClampMinutes(int m) { return Math.Max(0, Math.Min(1439, m)); }

        void SetDefaults()
        {
            TargetName = "bedtime";
            TargetMinutes = 23 * 60 + 30;
            ResetMinutes = 0;
            Extras = new List<TimePoint>();
            ShowLabel = ShowClock = ShowBar = ColorAlert = FadeOnHover = true;
            BackgroundOpacity = 0.85;
        }

        // Settings live next to the exe, so the whole folder can be moved.
        public static string FilePath
        {
            get { return Path.Combine(AppDomain.CurrentDomain.BaseDirectory, "settings.json"); }
        }

        public static AppSettings Load()
        {
            if (!File.Exists(FilePath)) return new AppSettings();
            try
            {
                using (FileStream f = File.OpenRead(FilePath))
                    return (AppSettings)new DataContractJsonSerializer(typeof(AppSettings)).ReadObject(f);
            }
            catch (Exception)
            {
                // Damaged file: keep a backup, then fall back to defaults.
                try { File.Copy(FilePath, FilePath + ".bad", true); } catch (Exception) { }
                return new AppSettings();
            }
        }

        public void Save()
        {
            string temp = FilePath + ".tmp";
            using (FileStream f = File.Create(temp))
            using (var w = JsonReaderWriterFactory.CreateJsonWriter(f, new UTF8Encoding(false), false, true))
                new DataContractJsonSerializer(typeof(AppSettings)).WriteObject(w, this);
            if (File.Exists(FilePath)) File.Replace(temp, FilePath, null);
            else File.Move(temp, FilePath);
        }
    }
}
