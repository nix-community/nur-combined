//
// Copyright (c) Fela Ameghino 2015-2026
//
// Distributed under the GNU General Public License v3.0. (See accompanying
// file LICENSE or copy at https://www.gnu.org/licenses/gpl-3.0.txt)
//

using Microsoft.UI.Xaml.Controls;

namespace Telegram.Controls.Messages.Service
{
    // The chat data templates name these wallet-only message bodies. Their full implementations
    // need the native wallet service, which this head does not build.
    public sealed partial class MessageTonWalletTransferContent : UserControl
    {
    }

    public sealed partial class MessageUpgradedGiftOnChainPurchaseOfferContent : UserControl
    {
    }
}
