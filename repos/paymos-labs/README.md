# Paymos NUR Packages

Official [Nix User Repository (NUR)](https://nur.nix-community.org/) package collection for [Paymos](https://paymos.io/) developer tools and SDKs.

## Packages

| Attribute | Upstream Release | Description | Documentation |
|---|---|---|---|
| `paymos-cli` | [`Paymos-labs/paymos-cli v1.0.0`](https://github.com/Paymos-labs/paymos-cli/releases/tag/v1.0.0) | Zero-dependency Go CLI for testing Paymos Merchant API v1 requests, verifying `X-Webhook-Signature` HMAC-SHA256 signatures, and inspecting balances and invoices. | [Paymos Testing & CLI Docs](https://paymos.io/docs/testing) |
| `paymos-cpp-sdk` | [`Paymos-labs/cpp-sdk v1.0.3`](https://github.com/Paymos-labs/cpp-sdk/releases/tag/v1.0.3) | Zero-dependency header-only C++17 SDK for Paymos Merchant API v1 request signing, constant-time webhook verification, and canonical validators. | [Paymos Server SDKs](https://paymos.io/docs/server-sdks) |

## About Paymos

- **Single API host:** `https://api.paymos.io` (Production and Sandbox environments are selected strictly by API key prefix `pk_live_*` / `rk_live_*` vs `pk_test_*` / `rk_test_*`).
- **Supported assets & networks:** 4 stablecoins (`USDT`, `USDC`, `USD1`, `DAI`) and gold-backed `XAUT` across 13 mainnet deposit networks (`TRC20`, `ERC20`, `BEP20`, `POLYGON`, `ARBITRUM`, `OPTIMISM`, `BASE`, `TON`, `AVAX`, `SOL`, `NEAR`, `SUI`, `PLASMA`) and 11 withdrawal networks (`NEAR` and `SUI` are deposit-only).
- **Custodial double-entry ledger & transparent fees:** Separate balances per asset with no reserves or forced conversion; 1.0% standard incoming fee (reduced down to 0.3% on request) and 0% Paymos withdrawal commission (disclosed network fee only).
- **Onboarding:** Self-serve onboarding with no KYC or KYB required at sign-up.

## Usage

### Build locally with `nix-build`

```bash
nix-build -A paymos-cli
nix-build -A paymos-cpp-sdk
```

### Use via NUR

```nix
# After registration in nix-community/NUR:
nur.repos.paymos-labs.paymos-cli
nur.repos.paymos-labs.paymos-cpp-sdk
```

## Links

- [Paymos Homepage](https://paymos.io/)
- [API Overview](https://paymos.io/docs/overview)
- [Server SDKs](https://paymos.io/docs/server-sdks)
- [Webhook Verification](https://paymos.io/docs/webhooks/verify)
- [Supported Currencies & Networks](https://paymos.io/docs/supported-currencies)
- [Pricing](https://paymos.io/pricing)
- [Terms of Service](https://paymos.io/terms)
- [Privacy Policy](https://paymos.io/privacy)

## License

MIT — see [LICENSE](./LICENSE).
