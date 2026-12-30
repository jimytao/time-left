using System;

namespace TimeLeft
{
    /// <summary>Geometry for moving and resizing, no UI. All units are physical pixels.</summary>
    public static class DragMath
    {
        /// <summary>Moves, snapping to a screen edge when close to it.</summary>
        public static RECT Move(RECT from, int dx, int dy, RECT screen, int snap)
        {
            int x = from.Left + dx, y = from.Top + dy;
            if (Math.Abs(x - screen.Left) < snap) x = screen.Left;
            else if (Math.Abs(x + from.Width - screen.Right) < snap) x = screen.Right - from.Width;
            if (Math.Abs(y - screen.Top) < snap) y = screen.Top;
            else if (Math.Abs(y + from.Height - screen.Bottom) < snap) y = screen.Bottom - from.Height;
            return RECT.Of(x, y, from.Width, from.Height);
        }

        /// <summary>
        /// Resizes. edgeX/edgeY are -1, 0 or 1 for the dragged left/right and top/bottom edge. Corners keep proportions; the opposite edge stays put.
        /// </summary>
        public static RECT Resize(RECT from, int edgeX, int edgeY, int dx, int dy, double minW, double minH)
        {
            double w = from.Width + edgeX * dx, h = from.Height + edgeY * dy;
            if (edgeX != 0 && edgeY != 0)
            {
                double scale = Math.Max(w / from.Width, h / from.Height);
                scale = Math.Max(scale, Math.Max(minW / from.Width, minH / from.Height));
                w = from.Width * scale;
                h = from.Height * scale;
            }
            int iw = (int)Math.Round(edgeX == 0 ? w : Math.Max(minW, w));
            int ih = (int)Math.Round(edgeY == 0 ? h : Math.Max(minH, h));
            return RECT.Of(edgeX < 0 ? from.Right - iw : from.Left, edgeY < 0 ? from.Bottom - ih : from.Top, iw, ih);
        }

        /// <summary>Grows or shrinks. The edges nearest to the edge of the screen stay put.</summary>
        public static RECT Scale(RECT r, double byWidth, double byHeight, RECT screen)
        {
            int w = (int)Math.Round(r.Width * byWidth), h = (int)Math.Round(r.Height * byHeight);
            bool right = r.Left + r.Right > screen.Left + screen.Right, bottom = r.Top + r.Bottom > screen.Top + screen.Bottom;
            return RECT.Of(right ? r.Right - w : r.Left, bottom ? r.Bottom - h : r.Top, w, h);
        }

        /// <summary>Keeps the whole rectangle on screen.</summary>
        public static RECT Keep(RECT r, RECT screen)
        {
            int w = Math.Min(r.Width, screen.Width), h = Math.Min(r.Height, screen.Height);
            return RECT.Of(Math.Max(screen.Left, Math.Min(screen.Right - w, r.Left)),
                           Math.Max(screen.Top, Math.Min(screen.Bottom - h, r.Top)), w, h);
        }
    }
}
