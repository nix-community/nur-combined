//
// Copyright (c) Fela Ameghino 2015-2026
//
// Distributed under the GNU General Public License v3.0. (See accompanying
// file LICENSE or copy at https://www.gnu.org/licenses/gpl-3.0.txt)
//

using System;
using System.Collections.Generic;
using System.Numerics;
using Windows.Foundation;

namespace Telegram.Native
{
    /// <summary>
    /// Managed replacement for Telegram.Native's retained DirectWrite text layout. It keeps the
    /// text and entities a caller handed to CreateTextFormat2 and delegates each query to
    /// UnoTextLayout, which measures with the same Uno text engine that paints the app.
    /// </summary>
    public sealed partial class TextFormat
    {
        private readonly string _text;
        private readonly IList<TextStylePart> _entities;

        public TextFormat()
            : this(string.Empty, Array.Empty<TextStylePart>())
        {
        }

        public TextFormat(string text, IList<TextStylePart> entities)
        {
            _text = text ?? string.Empty;
            _entities = entities ?? Array.Empty<TextStylePart>();
        }

        public Vector2 ContentEnd(double fontSize, double width)
        {
            return UnoTextLayout.ContentEnd(_text, _entities, fontSize, width);
        }

        public Vector2 ContentWidths(double fontSize, double width, bool rtl)
        {
            var lines = UnoTextLayout.LineMetrics(_text, _entities, fontSize, width, rtl);
            if (lines.Count == 0)
            {
                return Vector2.Zero;
            }

            var narrowest = float.MaxValue;
            var widest = 0f;

            foreach (var line in lines)
            {
                narrowest = Math.Min(narrowest, (float)line.Width);
                widest = Math.Max(widest, (float)line.Width);
            }

            return new Vector2(narrowest, widest);
        }

        public MaxLinesMetrics MaxLines(int offset, int length, double fontSize, double width, bool rtl, int maxLines)
        {
            return UnoTextLayout.MaxLines(_text, offset, length, _entities, fontSize, width, rtl, maxLines);
        }

        public IList<Rect> RangeMetrics(int offset, int length, double fontSize, double width, bool rtl, bool wrap, int maxLines)
        {
            if (maxLines > 0)
            {
                var metrics = MaxLines(0, _text.Length, fontSize, width, rtl, maxLines);
                length = Math.Min(length, Math.Max(0, metrics.TruncatedOffset - offset));
            }

            return UnoTextLayout.RangeMetrics(_text, offset, length, _entities, fontSize, width, rtl, wrap);
        }

        public IList<Rect> LineMetrics(int offset, int length, double fontSize, double width, bool rtl, bool wrap)
        {
            return UnoTextLayout.RangeMetrics(_text, offset, length, _entities, fontSize, width, rtl, wrap);
        }

        public int TrimLine(double fontSize, double width, bool rtl, int line, double reserve)
        {
            if (line < 0)
            {
                return -1;
            }

            var metrics = MaxLines(0, _text.Length, fontSize, width, rtl, line + 1);
            return metrics.TruncatedOffset > 0 ? metrics.TruncatedOffset : -1;
        }
    }
}
