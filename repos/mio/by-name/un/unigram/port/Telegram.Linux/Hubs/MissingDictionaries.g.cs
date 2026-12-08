// Empty placeholders for merged XAML dictionaries excluded from the desktop subset.
// Uno throws "Cannot locate resource" when materializing a MergedDictionary whose Source
// is unregistered; registering an empty dictionary lets the rest of the tree load cleanly.
using Microsoft.UI.Xaml;

namespace Telegram
{
    public static class MissingDictionaries
    {
        public static void Register()
        {
            Register("ms-appx:///Controls/Messages/Content/InstantContent.xaml");
            Register("ms-appx:///Controls/Messages/Content/PaidMediaContent.xaml");
            Register("ms-appx:///Controls/Messages/Content/PreviewContent.xaml");
            Register("ms-appx:///Controls/Messages/Content/StakeDiceContent.xaml");
            Register("ms-appx:///Controls/Messages/Content/WidgetContent.xaml");
            Register("ms-appx:///Controls/Messages/Service/MessageTonWalletTransferContent.xaml");
            Register("ms-appx:///Controls/Messages/Service/MessageUpgradedGiftOnChainPurchaseOfferContent.xaml");
            Register("ms-appx:///Controls/Messages/MessageFactCheck.xaml");
            Register("ms-appx:///Controls/Messages/MessageSummary.xaml");
        }

        private static void Register(string uri)
        {
            global::Uno.UI.ResourceResolver.RegisterResourceDictionaryBySource(uri, context: null, dictionary: () => new ResourceDictionary());
        }
    }
}
