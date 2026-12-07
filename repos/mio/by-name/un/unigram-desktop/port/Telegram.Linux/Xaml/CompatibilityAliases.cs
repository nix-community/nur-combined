//
// Copyright (c) Fela Ameghino 2015-2026
//
// Distributed under the GNU General Public License v3.0. (See accompanying
// file LICENSE or copy at https://www.gnu.org/licenses/gpl-3.0.txt)
//

namespace Telegram
{
    /// <summary>
    /// Shared 13.3.1 sources use these names from implicit WinUI globals. Keeping them in the
    /// Telegram namespace avoids colliding with files that already declare local aliases.
    /// </summary>
    public static class Colors
    {
        public static Windows.UI.Color Black => Microsoft.UI.Colors.Black;
        public static Windows.UI.Color Blue => Microsoft.UI.Colors.Blue;
        public static Windows.UI.Color Cyan => Microsoft.UI.Colors.Cyan;
        public static Windows.UI.Color Gray => Microsoft.UI.Colors.Gray;
        public static Windows.UI.Color Lime => Microsoft.UI.Colors.Lime;
        public static Windows.UI.Color Magenta => Microsoft.UI.Colors.Magenta;
        public static Windows.UI.Color Orange => Microsoft.UI.Colors.Orange;
        public static Windows.UI.Color PaleGoldenrod => Microsoft.UI.Colors.PaleGoldenrod;
        public static Windows.UI.Color Red => Microsoft.UI.Colors.Red;
        public static Windows.UI.Color SlateGray => Microsoft.UI.Colors.SlateGray;
        public static Windows.UI.Color Transparent => Microsoft.UI.Colors.Transparent;
        public static Windows.UI.Color White => Microsoft.UI.Colors.White;
        public static Windows.UI.Color Yellow => Microsoft.UI.Colors.Yellow;
    }

    public static class FontWeights
    {
        public static Windows.UI.Text.FontWeight Bold => Microsoft.UI.Text.FontWeights.Bold;
        public static Windows.UI.Text.FontWeight Normal => Microsoft.UI.Text.FontWeights.Normal;
        public static Windows.UI.Text.FontWeight SemiBold => Microsoft.UI.Text.FontWeights.SemiBold;
    }
}
