//
// Copyright (c) Fela Ameghino 2015-2026
//
// Distributed under the GNU General Public License v3.0. (See accompanying
// file LICENSE or copy at https://www.gnu.org/licenses/gpl-3.0.txt)
//

using System.Collections.Generic;
using System.Threading.Tasks;
using Telegram.Navigation.Services;
using Telegram.Td.Api;
using Windows.Devices.Geolocation;

namespace Telegram.Services
{
    // Copied from Telegram/Services/LocationService.cs, whose implementation needs
    // ExtendedExecution for live locations; keep in sync with it.
    public readonly struct GetVenuesResult
    {
        public string NextOffset { get; }

        public List<Venue> Venues { get; }

        public GetVenuesResult(string offset, List<Venue> venues)
        {
            NextOffset = offset;
            Venues = venues;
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

    /// <summary>
    /// The Linux LocationService: no geolocation (Uno has no provider on X11), so tracking,
    /// current position and weather always come back empty.
    /// </summary>
    public partial class LocationService : ILocationService
    {
        private readonly IClientService _clientService;

        public LocationService(IClientService clientService)
        {
            _clientService = clientService;
        }

        public bool HasLocationAccess => false;

        public Task<Geolocator> StartTrackingAsync()
        {
            return Task.FromResult<Geolocator>(null);
        }

        public void StopTracking()
        {
        }

        public Task<Location> GetPositionAsync(INavigationService navigation)
        {
            return Task.FromResult<Location>(null);
        }

        public Task<CurrentWeather> GetCurrentWeatherAsync(INavigationService navigation)
        {
            return Task.FromResult<CurrentWeather>(null);
        }
    }
}
