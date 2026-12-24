//
// Copyright (c) Fela Ameghino 2015-2026
//
// Distributed under the GNU General Public License v3.0. (See accompanying
// file LICENSE or copy at https://www.gnu.org/licenses/gpl-3.0.txt)
//

using Microsoft.UI.Xaml;
using Telegram.Td.Api;
using Windows.UI.Text.Core;

namespace Telegram.Controls.RichEditor
{
    /// <summary>
    /// Compatibility surface for the native rich editor, inheriting <see cref="FormattedTextBox"/>
    /// rather than shadowing its <see cref="IFormattedTextInput"/> implementation.
    /// </summary>
    public sealed partial class MessageTextBox : FormattedTextBox, IFormattedTextInput
    {
        public DependencyObject FocusTarget => this;

        public bool IsSpellCheckEnabled { get; set; }

        public bool IsTextPredictionEnabled { get; set; }

        public CoreTextInputScope TextInputScope { get; set; } = CoreTextInputScope.Text;

        public object ControlledList { get; set; }

        public override void SetInlinePlaceholder(string prefix, string hint)
        {
            PlaceholderText = hint;
        }

        public FormattedText PeekFormattedText() => GetFormattedText(false, false);
    }

    public sealed partial class RichEditorView : Microsoft.UI.Xaml.Controls.TextBox
    {
    }
}
