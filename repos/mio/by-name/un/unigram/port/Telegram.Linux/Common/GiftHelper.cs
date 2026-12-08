//
// Copyright (c) Fela Ameghino 2015-2026
//
// Distributed under the GNU General Public License v3.0. (See accompanying
// file LICENSE or copy at https://www.gnu.org/licenses/gpl-3.0.txt)
//

using System;
using System.Globalization;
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

    /// <summary>
    /// Display helpers used by the shared gift and wallet surfaces. The Linux head does not carry
    /// the premium wallet popups, so recipient selection and export remain inert here.
    /// </summary>
    public static class GiftHelper
    {
        private const long NanogramsPerGram = 1_000_000_000;

        public static string FormatGramValue(long nanograms)
        {
            if (nanograms % NanogramsPerGram == 0)
            {
                return (nanograms / NanogramsPerGram).ToString("N0", CultureInfo.CurrentCulture);
            }

            var grams = nanograms / (double)NanogramsPerGram;
            return grams.ToString(Math.Abs(grams) >= 0.01 ? "0.##" : "0.####", CultureInfo.CurrentCulture);
        }

        public static string FormatGrams(long nanograms)
        {
            return NoBreak(string.Format(Strings.GiftOnchainGramAmount, FormatGramValue(nanograms)));
        }

        public static string NoBreak(string text)
        {
            return text.Replace(' ', '\u00a0');
        }

        public static string FormatUsd(IClientService clientService, long nanograms)
        {
            return null;
        }

        public static bool IsResaleInGrams(UpgradedGift gift)
        {
            return gift.ResaleParameters is GiftResaleParameters parameters && (parameters.GramOnly || gift.UsesOnChainResale);
        }

        public static string FormatResaleGrams(UpgradedGift gift, bool exact)
        {
            var parameters = gift.ResaleParameters;
            if (gift.UsesOnChainResale && parameters.GramAmount > 0)
            {
                return exact ? parameters.GramAmount.ToString(CultureInfo.InvariantCulture) : FormatGramValue(parameters.GramAmount);
            }

            return (parameters.GramCentCount / 100m).ToString("0.##", CultureInfo.CurrentCulture);
        }

        public static void ChooseRecipient(IClientService clientService, INavigationService navigationService)
        {
        }

        public static void Export(IClientService clientService, INavigationService navigation, ReceivedGift gift)
        {
        }
    }
}
