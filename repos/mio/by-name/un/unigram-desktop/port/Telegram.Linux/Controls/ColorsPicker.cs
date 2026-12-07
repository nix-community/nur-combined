//
// Copyright (c) Fela Ameghino 2015-2026
//
// Distributed under the GNU General Public License v3.0. (See accompanying
// file LICENSE or copy at https://www.gnu.org/licenses/gpl-3.0.txt)
//

using System;
using System.Collections.Generic;
using Microsoft.UI.Xaml.Controls;
using Windows.UI;

namespace Telegram.Controls
{
    public sealed class ColorsChangedEventArgs : EventArgs
    {
        public ColorsChangedEventArgs(IList<Color> colors)
        {
            NewColors = colors;
        }

        public IList<Color> NewColors { get; }
    }

    public sealed partial class ColorsPicker : UserControl
    {
        private IList<Color> _colors = Array.Empty<Color>();

        public int Maximum { get; set; }

        public IList<Color> Colors
        {
            get => _colors;
            set
            {
                _colors = value ?? Array.Empty<Color>();
                ColorsChanged?.Invoke(this, new ColorsChangedEventArgs(_colors));
            }
        }

        public void SelectAll()
        {
            ColorsChanged?.Invoke(this, new ColorsChangedEventArgs(Colors));
        }

        public event Windows.Foundation.TypedEventHandler<ColorsPicker, ColorsChangedEventArgs> ColorsChanged;
    }
}
