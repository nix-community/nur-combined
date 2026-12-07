//
// Copyright (c) Fela Ameghino 2015-2026
//
// Distributed under the GNU General Public License v3.0. (See accompanying
// file LICENSE or copy at https://www.gnu.org/licenses/gpl-3.0.txt)
//

using Windows.UI;

namespace Telegram.Controls
{
    public enum PencilTool
    {
        Pen,
        Arrow,
        Marker,
        Neon,
        Blur,
        Eraser,
        Text,
        Shape
    }

    public static class PencilTools
    {
        public static double GetDefaultWeight(PencilTool tool)
        {
            return tool switch
            {
                PencilTool.Pen or PencilTool.Arrow or PencilTool.Shape => 0.25,
                PencilTool.Marker or PencilTool.Neon => 0.5,
                _ => 1
            };
        }

        public static Color GetDefaultColor(PencilTool tool)
        {
            return tool switch
            {
                PencilTool.Arrow => Color.FromArgb(0xFF, 0xFF, 0x8A, 0x00),
                PencilTool.Marker => Color.FromArgb(0xFF, 0xFF, 0xD6, 0x0A),
                PencilTool.Neon => Color.FromArgb(0xFF, 0x34, 0xC7, 0x59),
                PencilTool.Text => Color.FromArgb(0xFF, 0xFF, 0xFF, 0xFF),
                _ => Color.FromArgb(0xFF, 0xFF, 0x45, 0x3A)
            };
        }
    }

    public enum BitmapProportions
    {
        Custom,
        Original,
        Square,
        TwoOverThree,
        ThreeOverFive,
        ThreeOverFour,
        FourOverFive,
        FiveOverSeven,
        NineOverSixteen,
        ThreeOverTwo,
        FiveOverThree,
        FourOverThree,
        FiveOverFour,
        SevenOverFive,
        SixteenOverNine
    }

    public sealed class SmoothPathBuilder
    {
    }
}
