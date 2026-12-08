//
// Copyright (c) Fela Ameghino 2015-2026
//
// Distributed under the GNU General Public License v3.0. (See accompanying
// file LICENSE or copy at https://www.gnu.org/licenses/gpl-3.0.txt)
//

// WinUI's XAML compiler emits UnloadObject(DependencyObject) for x:Load="False" elements;
// Uno's generator does not. Supply the required methods on each partial type that calls it.

using Microsoft.UI.Xaml;
using Microsoft.UI.Xaml.Markup;

namespace Telegram.Controls
{
    public partial class UserControlEx
    {
        protected void UnloadObject(DependencyObject element)
        {
            if (element != null)
            {
                XamlMarkupHelper.UnloadObject(element);
            }
        }
    }

    public sealed partial class StickerPanel
    {
        // UnloadAtIndex has already deactivated/collapsed the drawer; keeping the element
        // materialized avoids needing the internal ElementStub reference.
        private void UnloadObject(DependencyObject element)
        {
        }
    }
}

namespace Telegram.Controls.Cells
{
    public sealed partial class FileDownloadCell
    {
        // Collapse the section header when the cell is no longer first in its section.
        private void UnloadObject(DependencyObject element)
        {
            if (element is UIElement visible)
            {
                visible.Visibility = Visibility.Collapsed;
            }
        }
    }
}
