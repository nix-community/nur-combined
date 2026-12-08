//
// Copyright (c) Fela Ameghino 2015-2026
//
// Distributed under the GNU General Public License v3.0. (See accompanying
// file LICENSE or copy at https://www.gnu.org/licenses/gpl-3.0.txt)
//

using System;
using System.Collections.Generic;
using Telegram.Common;
using Telegram.Controls.Chats;
using Telegram.Controls.Messages;
using Telegram.Navigation;
using Telegram.Services;
using Telegram.Td;
using Telegram.Td.Api;
using Windows.ApplicationModel.DataTransfer;
using Microsoft.UI.Xaml;
using Microsoft.UI.Xaml.Controls;

namespace Telegram.Controls
{
    [Flags]
    public enum FormattedTextEntity
    {
        None = 0,
        Bold = 1,
        Italic = 2,
        Underline = 4,
        Strikethrough = 8,
        Mono = 16,
        Spoiler = 32,
        Quote = 64,
        TextUrl = 128,
        CustomEmoji = 256,
        Mention = 512,
        Date = 1024,
        All = Bold | Italic | Underline | Strikethrough | Mono | Spoiler | Quote | TextUrl | CustomEmoji | Mention | Date,
        Checklist = Bold | Italic | Underline | Strikethrough | Spoiler | CustomEmoji
    }

    public partial class PreparedText : FormattedText
    {
        public PreparedText(FormattedText formattedText, bool updateOrderOfInstalledStickerSets)
        {
            Text = formattedText?.Text ?? string.Empty;
            Entities = formattedText?.Entities;
            UpdateOrderOfInstalledStickerSets = updateOrderOfInstalledStickerSets;
        }

        public bool UpdateOrderOfInstalledStickerSets { get; }
    }

    // Plain TextBox stub for FormattedTextBox: upstream derives from RichEditBox with custom emoji
    // and rich text document formatting, neither of which Uno Skia implements.
    // CaptionTextBox derives from this (matching upstream's inheritance hierarchy).
    public partial class FormattedTextBox : TextBox, IFormattedTextInput
    {
        private EventHandler _selectionChanged;

        public FormattedTextBox()
        {
            Document = new ChatTextDocument();
            TextChanged += (_, _) => ContentChanged?.Invoke(this, EventArgs.Empty);
            SelectionChanged += (_, _) => _selectionChanged?.Invoke(this, EventArgs.Empty);
        }

        public ChatTextDocument Document { get; }

        public ViewModelBase ViewModel { get; set; }

        public IClientService ClientService { get; set; }

        public long ChatId { get; set; }

        public CustomEmojiCanvas CustomEmoji { get; set; }

        public FormattedTextEntity AllowedEntities { get; set; }

        public bool IsEmpty => string.IsNullOrEmpty(Text);

        public FocusState InputFocusState => FocusState;

        public bool IsSelectionEmpty => SelectionLength == 0;

        public int CaretOffset => SelectionStart + SelectionLength;

        public bool IsCaretAtStart => SelectionLength == 0 && SelectionStart == 0;

        public bool IsCaretAtEnd => SelectionLength == 0 && SelectionStart >= (Text ?? string.Empty).Length;

        public bool HasOpenSuggestions => false;

        public bool IsReplaceEmojiEnabled { get; set; }

        public bool IsSubmitEnabled { get; set; } = true;

        public event EventHandler ContentChanged;

        event EventHandler IFormattedTextInput.SelectionChanged
        {
            add => _selectionChanged += value;
            remove => _selectionChanged -= value;
        }

        public event EventHandler Submitted;

        public event EventHandler<FormattedTextPasteEventArgs> PasteRequested;

        public static bool IsUnsafe(string text) => false;

        public bool FocusInput(FocusState state) => Focus(state);

        public void MoveCaretToEnd()
        {
            SelectionStart = (Text ?? string.Empty).Length;
            SelectionLength = 0;
        }

        public void SplitAtSelection(out FormattedText before, out FormattedText after)
        {
            var current = Text ?? string.Empty;
            var start = Math.Clamp(SelectionStart, 0, current.Length);
            var end = Math.Clamp(start + SelectionLength, start, current.Length);
            before = ClientEx.ParseMarkdown(current.Substring(0, start), Array.Empty<TextEntity>());
            after = ClientEx.ParseMarkdown(current.Substring(end), Array.Empty<TextEntity>());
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
            var current = Text ?? string.Empty;
            var safeStart = Math.Clamp(start, 0, current.Length);
            var end = Math.Clamp(SelectionStart + SelectionLength, safeStart, current.Length);
            var insert = text?.Text ?? string.Empty;
            Text = current.Substring(0, safeStart) + insert + current.Substring(end);
            SelectionStart = safeStart + insert.Length;
            SelectionLength = 0;
        }

        public virtual void SetInlinePlaceholder(string prefix, string hint)
        {
        }

        public PreparedText GetPreparedText(bool clear = false, bool parseMarkdown = true)
        {
            return new PreparedText(GetFormattedText(clear, parseMarkdown), false);
        }

        public void InsertFormattedText(FormattedText text)
        {
            InsertText(text?.Text ?? string.Empty);
        }

        public void InsertMention(string text, long userId)
        {
            InsertText((text ?? string.Empty) + " ");
        }

        public void SetText(string text)
        {
            SetText(text, null);
        }

        public void SetText(FormattedText text)
        {
            if (text == null)
            {
                SetText(null, null);
            }
            else
            {
                SetText(text.Text, text.Entities);
            }
        }

        public void SetText(string text, IReadOnlyList<TextEntity> entities)
        {
            var value = text ?? string.Empty;

            if (value.Length > 0 && entities != null && entities.Count > 0)
            {
                var markdown = ClientEx.GetMarkdownText(value, entities.ToVector());
                if (markdown != null)
                {
                    value = markdown.Text ?? value;
                }
            }

            if (value.Length > 0 && (value.IndexOf('\n') >= 0 || value.IndexOf('\r') >= 0))
            {
                AcceptsReturn = true;
            }

            Text = value;
            SelectionStart = Text.Length;
        }

        public void InsertText(string text)
        {
            var value = text ?? string.Empty;
            var current = Text ?? string.Empty;

            var start = Math.Clamp(SelectionStart, 0, current.Length);
            var length = Math.Clamp(SelectionLength, 0, current.Length - start);

            if (length > 0)
            {
                current = current.Remove(start, length);
            }

            Text = current.Insert(start, value);
            SelectionStart = start + value.Length;
        }

        public void InsertEmoji(Sticker sticker, bool track = false)
        {
        }

        // u-groupcall-compile-clean: `clear` mirrors the shared FormattedTextBox
        // (Telegram/Controls/FormattedTextBox.cs:1258), whose signature is
        // GetFormattedText(bool clear = false, ...). GroupCallWindow sends a chat message
        // with GetFormattedText(true) and relies on the box emptying itself as part of
        // the send -- without the parameter the text would stay behind after sending.
        // Optional, so the existing no-argument callers on this head are unchanged.
        public FormattedText GetFormattedText(bool clear = false, bool parseMarkdown = true)
        {
            var text = Text ?? string.Empty;
            text = text.Replace('\v', '\n').Replace('\r', '\n');

            if (clear)
            {
                ClearText();
            }

            return parseMarkdown
                ? ClientEx.ParseMarkdown(text, Array.Empty<TextEntity>())
                : new FormattedText(text, Array.Empty<TextEntity>());
        }

        // Matches Telegram/Controls/FormattedTextBox.cs:1620. The stub keeps no rich
        // document, so emptying Text and collapsing the selection is the whole of it.
        public void ClearText()
        {
            Text = string.Empty;
            SelectionStart = 0;
            SelectionLength = 0;
        }

        public bool CanPasteClipboardContent
        {
            get
            {
                try
                {
                    return Clipboard.GetContent()?.Contains(StandardDataFormats.Text) ?? false;
                }
                catch
                {
                    return false;
                }
            }
        }

        public async void PasteFromClipboard()
        {
            try
            {
                var package = Clipboard.GetContent();
                if (package != null && package.Contains(StandardDataFormats.Text))
                {
                    InsertText(await package.GetTextAsync());
                }
            }
            catch (Exception ex)
            {
                Logger.Error(ex);
            }
        }
    }
}

namespace Telegram.Controls.Chats
{
    public partial class ChatTextDocument
    {
        public ChatTextRange Selection { get; } = new ChatTextRange();

        public ChatTextRange GetRange(int startPosition, int endPosition)
        {
            return new ChatTextRange();
        }
    }

    public partial class ChatTextRange
    {
        public int StartPosition { get; set; }

        public int EndPosition { get; set; }

        public void SetRange(int startPosition, int endPosition)
        {
            StartPosition = startPosition;
            EndPosition = endPosition;
        }
    }
}
