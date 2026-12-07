//
// Copyright (c) Fela Ameghino 2015-2026
//
// Distributed under the GNU General Public License v3.0. (See accompanying
// file LICENSE or copy at https://www.gnu.org/licenses/gpl-3.0.txt)
//

using System.Threading.Tasks;
using Telegram.Navigation.Services;
using Telegram.Services;
using Telegram.Td.Api;

namespace Telegram.Common
{
    public static class GiftOnChainHelper
    {
        public static Task DepositAsync(IClientService clientService, INavigationService navigationService, object gift, MessageSender sender)
        {
            return Task.CompletedTask;
        }
    }
}
