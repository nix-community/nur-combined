//
// Copyright (c) Fela Ameghino 2015-2026
//
// Distributed under the GNU General Public License v3.0. (See accompanying
// file LICENSE or copy at https://www.gnu.org/licenses/gpl-3.0.txt)
//

using System;
using Microsoft.UI.Xaml.Controls;
using Telegram.Entities;
using Telegram.Services;

namespace Telegram.Controls
{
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
