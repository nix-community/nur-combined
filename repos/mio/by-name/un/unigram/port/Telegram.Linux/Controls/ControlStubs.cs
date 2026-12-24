//
// Copyright (c) Fela Ameghino 2015-2026
//
// Distributed under the GNU General Public License v3.0. (See accompanying
// file LICENSE or copy at https://www.gnu.org/licenses/gpl-3.0.txt)
//

using System;
using System.Collections;
using System.Collections.Generic;
using System.Linq;
using Microsoft.UI.Xaml.Controls;
using Telegram.Collections;
using Telegram.Entities;
using Telegram.Services;
using Telegram.Td.Api;
using Windows.Foundation;
using Windows.UI;

namespace Telegram.Controls
{
    public partial class FormattedTextInputHost
    {
        public object Input { get; set; }

        public bool CanPasteClipboardContent => Input is FormattedTextBox box && box.CanPasteClipboardContent;
    }

    public interface IAutocompleteTarget
    {
        IClientService ClientService { get; }

        void Accept(object item);
    }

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

        public event TypedEventHandler<ColorsPicker, ColorsChangedEventArgs> ColorsChanged;
    }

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

    public enum PollMediaSlot
    {
        Poll,
        Option,
        Explanation
    }

    public sealed partial class PollMediaButton : Control
    {
        public IClientService ClientService { get; set; }
        public PollMediaSlot Slot { get; set; }
        public PollMediaDraft Media { get; set; }
        public bool IsBusy { get; set; }
        public bool IsParsing { get; set; }
        public event EventHandler MediaChanged;
        public event EventHandler IsBusyChanged;
    }
}

namespace Telegram.Controls.Cells
{
    public partial class ChatThemeCell : Control
    {
    }
}

namespace Telegram.Controls.Chats
{
    public partial class ChatStartButton : Button
    {
    }

    public partial class ChatBackgroundPreview : Grid
    {
        public bool IsBubbleBackground { get; set; }
        public bool IsAnimated { get; set; }
        public BackgroundFill Fill { get; set; }
    }

    public interface IAutocompleteCollection : ICollection, IEnumerable<object>
    {
        string Query { get; }
        Orientation Orientation { get; }
        bool InsertOnKeyDown { get; }
    }

    public sealed partial class AutocompleteCollection : DiffObservableCollection<object>, IAutocompleteCollection
    {
        private IAutocompleteCollection _source;

        public AutocompleteCollection(IAutocompleteCollection source)
        {
            _source = source;
            Replace(source);
        }

        public IAutocompleteCollection Source => _source;

        public string Query => _source?.Query;

        public Orientation Orientation => _source?.Orientation ?? Orientation.Vertical;

        public bool InsertOnKeyDown => _source?.InsertOnKeyDown ?? false;

        public void Update(IAutocompleteCollection source)
        {
            if (_source != source)
            {
                Replace(source);
            }
        }

        public void Replace(IAutocompleteCollection source)
        {
            _source = source;
            ReplaceDiff(source?.Cast<object>().ToList() ?? new List<object>());
        }
    }
}

namespace Telegram.Controls.Messages.Service
{
    // Wallet-only message bodies referenced by chat data templates.
    public sealed partial class MessageTonWalletTransferContent : UserControl
    {
    }

    public sealed partial class MessageUpgradedGiftOnChainPurchaseOfferContent : UserControl
    {
    }
}

namespace Telegram.Entities
{
    public sealed partial class PollMediaDraft
    {
        public InputPollMedia Input { get; set; }
    }
}
