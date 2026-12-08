//
// Copyright (c) Fela Ameghino 2015-2026
//
// Distributed under the GNU General Public License v3.0. (See accompanying
// file LICENSE or copy at https://www.gnu.org/licenses/gpl-3.0.txt)
//

// Inert desktop stand-ins for Windows-only or excluded services (self-updater, Windows jump
// list, WinRT geolocation, settings search index, and profile story-tab args).

using System;
using System.Collections.Generic;
using System.Threading.Tasks;
using Telegram.Navigation.Services;
using Telegram.Td.Api;
using Windows.Devices.Geolocation;

namespace Telegram.Services
{
    public partial class CloudUpdateService : ICloudUpdateService
    {
        public CloudUpdate NextUpdate => null;

        public Task UpdateAsync(bool force) => Task.CompletedTask;

        public Task<bool> LaunchAsync() => Task.FromResult(false);

        public static Task<bool> LaunchAsync(bool checkAvailability) => Task.FromResult(false);
    }

    public interface IContactsService
    {
        Task JumpListAsync();
    }

    public partial class ContactsService : IContactsService
    {
        private readonly IClientService _clientService;

        public ContactsService(IClientService clientService, ISettingsService settingsService, IEventAggregator aggregator)
        {
            _clientService = clientService;
        }

        public Task JumpListAsync()
        {
            _clientService.Send(new SetOption("x_user_data_account", new OptionValueEmpty()));
            _clientService.Send(new SetOption("x_contact_list", new OptionValueEmpty()));
            _clientService.Send(new SetOption("x_annotation_list", new OptionValueEmpty()));
            return Task.CompletedTask;
        }
    }

    public interface ILocationService
    {
        Task<Geolocator> StartTrackingAsync();
        void StopTracking();
        Task<Location> GetPositionAsync(INavigationService navigation);
        bool HasLocationAccess { get; }
        Task<CurrentWeather> GetCurrentWeatherAsync(INavigationService navigation);
    }

    public partial class LocationService : ILocationService
    {
        public LocationService(IClientService clientService)
        {
        }

        public bool HasLocationAccess => false;

        public Task<Geolocator> StartTrackingAsync() => Task.FromResult<Geolocator>(null);

        public void StopTracking()
        {
        }

        public Task<Location> GetPositionAsync(INavigationService navigation) => Task.FromResult<Location>(null);

        public Task<CurrentWeather> GetCurrentWeatherAsync(INavigationService navigation) => Task.FromResult<CurrentWeather>(null);
    }

    public interface ISettingsSearchService
    {
        IEnumerable<SettingsSearchEntry> Search(string query);
    }

    public abstract class SettingsSearchEntry
    {
        protected SettingsSearchEntry(string text)
        {
            Text = text;
        }

        public string Text { get; set; }

        public SettingsSearchEntry Parent { get; set; }

        public abstract SettingsSearchEntry Clone();
    }

    public partial class SettingsSearchService : ISettingsSearchService
    {
        public IEnumerable<SettingsSearchEntry> Search(string query) => Array.Empty<SettingsSearchEntry>();
    }
}

namespace Telegram.Views.Chats
{
    public enum ChatStoriesType
    {
        Pinned,
        Archive
    }

    public partial class ChatStoriesArgs
    {
        public ChatStoriesArgs(long chatId, ChatStoriesType type)
        {
            ChatId = chatId;
            Type = type;
        }

        public long ChatId { get; set; }
        public ChatStoriesType Type { get; set; }
    }
}
