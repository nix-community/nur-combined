//
// Copyright (c) Fela Ameghino 2015-2026
//
// Distributed under the GNU General Public License v3.0. (See accompanying
// file LICENSE or copy at https://www.gnu.org/licenses/gpl-3.0.txt)
//

using Microsoft.UI.Xaml;
using Microsoft.UI.Xaml.Controls;
using Microsoft.UI.Xaml.Media;
using Microsoft.UI.Text;
using System.Collections.Generic;
using Telegram.Common;
using Telegram.Services;
using Telegram.Td.Api;
using Windows.Foundation;

namespace Telegram.Controls
{
    public partial class DirectTextBlock : ContentControl
    {
        public DirectTextBlock()
        {
            DefaultStyleKey = typeof(DirectTextBlock);
        }

        public static readonly DependencyProperty FontFamilyProperty = DependencyProperty.Register(
            "FontFamily", typeof(FontFamily), typeof(DirectTextBlock), new PropertyMetadata(null));

        public FontFamily FontFamily
        {
            get => (FontFamily)GetValue(FontFamilyProperty);
            set => SetValue(FontFamilyProperty, value);
        }

        public static readonly DependencyProperty ForegroundProperty = DependencyProperty.Register(
            "Foreground", typeof(Brush), typeof(DirectTextBlock), new PropertyMetadata(null));

        public Brush Foreground
        {
            get => (Brush)GetValue(ForegroundProperty);
            set => SetValue(ForegroundProperty, value);
        }

        public static readonly DependencyProperty HyperlinkForegroundProperty = DependencyProperty.Register(
            "HyperlinkForeground", typeof(Brush), typeof(DirectTextBlock), new PropertyMetadata(null));

        public Brush HyperlinkForeground
        {
            get => (Brush)GetValue(HyperlinkForegroundProperty);
            set => SetValue(HyperlinkForegroundProperty, value);
        }

        public static readonly DependencyProperty IconForegroundProperty = DependencyProperty.Register(
            "IconForeground", typeof(Brush), typeof(DirectTextBlock), new PropertyMetadata(null));

        public Brush IconForeground
        {
            get => (Brush)GetValue(IconForegroundProperty);
            set => SetValue(IconForegroundProperty, value);
        }

        public static readonly DependencyProperty SelectionHighlightColorProperty = DependencyProperty.Register(
            "SelectionHighlightColor", typeof(Brush), typeof(DirectTextBlock), new PropertyMetadata(null));

        public Brush SelectionHighlightColor
        {
            get => (Brush)GetValue(SelectionHighlightColorProperty);
            set => SetValue(SelectionHighlightColorProperty, value);
        }
        public double FontSize { get; set; }

        public int MaxLines { get; set; }

        public bool IsTextSelectionEnabled { get; set; }

        public bool IsSelectionEnabled { get; set; }

        public bool AdjustLineEnding { get; set; } = true;

        public event System.EventHandler<TextEntityClickEventArgs> TextEntityClick;

        public void Clear()
        {
        }

        public void Recycle()
        {
        }

        public void SetCode(string language)
        {
            _ = language;
        }

        public void SetQuery(string query, bool force = false)
        {
            _ = query;
            _ = force;
        }

        public void ShowHideSkeleton(bool show)
        {
            _ = show;
        }

        public void SetText(IClientService clientService, StyledText styled, int first, int last)
        {
            _ = clientService;
            _ = styled;
            _ = first;
            _ = last;
        }

        public void SetText(IClientService clientService, StyledText styled)
        {
            _ = clientService;
            _ = styled;
        }

        public void SetText(StyledText styled)
        {
            _ = styled;
        }

        public void SetText(IClientService clientService, RichText text)
        {
            _ = clientService;
            _ = text;
        }

        public IList<Rect> GetHighlightRectangles(int from, int to)
        {
            _ = from;
            _ = to;
            return Array.Empty<Rect>();
        }

        public TextEntityClickEventArgs GetEntityFromPoint(Point point)
        {
            _ = point;
            return null;
        }

        public TextEntityClickEventArgs GetFocusedEntity() => null;

    }
}
