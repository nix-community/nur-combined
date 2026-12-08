//
// Copyright (c) Fela Ameghino 2015-2026
//
// Distributed under the GNU General Public License v3.0. (See accompanying
// file LICENSE or copy at https://www.gnu.org/licenses/gpl-3.0.txt)
//

using Microsoft.UI.Xaml.Controls;
using Microsoft.UI.Xaml;

namespace Telegram.Controls
{
    public static class TextBoxExtensions
    {
        public static bool FocusInput(this TextBox textBox, FocusState state)
        {
            return textBox.Focus(state);
        }
    }
}
