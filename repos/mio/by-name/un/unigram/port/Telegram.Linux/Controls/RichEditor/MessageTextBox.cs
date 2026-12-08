//
// Copyright (c) Fela Ameghino 2015-2026
//
// Distributed under the GNU General Public License v3.0. (See accompanying
// file LICENSE or copy at https://www.gnu.org/licenses/gpl-3.0.txt)
//

using System;
using Telegram.Common;
using Telegram.Services;
using Telegram.Td;
using Telegram.Td.Api;
using Microsoft.UI.Xaml;
using Windows.UI.Text.Core;

namespace Telegram.Controls.RichEditor
{
    /// <summary>
    /// Compatibility surface for the native rich editor, backed by the port's plain TextBox.
    /// The full editor depends on a native text engine and WinUI resource dictionary that Uno
    /// cannot generate in this head.
    /// </summary>
    public sealed partial class MessageTextBox : FormattedTextBox, IFormattedTextInput
    {
        public MessageTextBox()
        {
            TextChanged += (_, _) => ContentChanged?.Invoke(this, EventArgs.Empty);
        }

        public DependencyObject FocusTarget => this;

        public FocusState InputFocusState => FocusState;

        public bool IsReplaceEmojiEnabled { get; set; }
        public bool IsSpellCheckEnabled { get; set; }
        public bool IsTextPredictionEnabled { get; set; }
        public bool IsSubmitEnabled { get; set; }
        public bool HasOpenSuggestions => false;

        public CoreTextInputScope TextInputScope { get; set; } = CoreTextInputScope.Text;

        public object ControlledList { get; set; }

        public IClientService ClientService { get; set; }

        public long ChatId { get; set; }

        public bool IsSelectionEmpty => SelectionLength == 0;
        public int CaretOffset => SelectionStart + SelectionLength;
        public bool IsCaretAtStart => SelectionLength == 0 && SelectionStart == 0;
        public bool IsCaretAtEnd => SelectionLength == 0 && SelectionStart == (Text?.Length ?? 0);

        public event EventHandler ContentChanged;
        event EventHandler IFormattedTextInput.SelectionChanged
        {
            add { }
            remove { }
        }

        public event EventHandler Submitted;
        public event EventHandler<FormattedTextPasteEventArgs> PasteRequested;

        public PreparedText GetPreparedText(bool clear = false, bool parseMarkdown = true)
        {
            return new PreparedText(GetFormattedText(clear), false);
        }

        public void InsertFormattedText(FormattedText text)
        {
            InsertText(text?.Text);
        }

        public void InsertMention(string text, long userId)
        {
            InsertText(text);
        }

        public void InsertEmoji(Sticker sticker, bool track = false)
        {
            InsertEmoji(sticker);
        }

        public void MoveCaretToEnd()
        {
            SelectionStart = Text?.Length ?? 0;
            SelectionLength = 0;
        }

        public void SplitAtSelection(out FormattedText before, out FormattedText after)
        {
            var text = Text ?? string.Empty;
            var start = Math.Clamp(SelectionStart, 0, text.Length);
            var end = Math.Clamp(start + SelectionLength, start, text.Length);
            before = ClientEx.ParseMarkdown(text.Substring(0, start), Array.Empty<TextEntity>());
            after = ClientEx.ParseMarkdown(text.Substring(end), Array.Empty<TextEntity>());
        }

        public bool TryGetQuery(out AutocompleteEntity entity, out string query, out int start)
        {
            entity = default;
            query = null;
            start = 0;
            return false;
        }

        public void ReplaceQuery(int start, FormattedText text)
        {
            var value = Text ?? string.Empty;
            start = Math.Clamp(start, 0, value.Length);
            var end = Math.Clamp(CaretOffset, start, value.Length);
            Text = value.Remove(start, end - start).Insert(start, text?.Text ?? string.Empty);
            SelectionStart = start + (text?.Text?.Length ?? 0);
            SelectionLength = 0;
        }

        public void SetInlinePlaceholder(string prefix, string hint)
        {
            PlaceholderText = hint;
        }

        public bool FocusInput(FocusState state)
        {
            return Focus(state);
        }
    }

    public sealed partial class RichEditorView : Microsoft.UI.Xaml.Controls.TextBox
    {
    }
}
