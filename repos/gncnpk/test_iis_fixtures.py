import unittest

from iis_fixtures import Request, find_fixture, nemesiis_path

WINSXS = (
    "/windows/winsxs/amd64_netfx4-aspnet_webadmin_"
    "b03f5f7f11d50a3a_4.0.15744.161_none_9c8db9a4a9f36602/default.aspx/"
)
PROBE = (
    "Shared Sub New Dim r=HttpContext.Current.Response "
    'r.Headers("X-Nemesiis")="71cc7971" End Sub'
)


def request(path: str, target: str | None = None) -> Request:
    return Request.decoded(path, target or path, [("Host", "example")], b"")


class NemesiisPathTests(unittest.TestCase):
    def test_original_x_segment_still_matches(self) -> None:
        req = request(f"/(X(A))/payload/../../..{WINSXS}ssss/..")
        self.assertTrue(nemesiis_path(req))

    def test_original_x_segment_webadminfiles_still_matches(self) -> None:
        req = request("/(X(A))/asp.netwebadminfiles/default.aspx/payload")
        self.assertTrue(nemesiis_path(req))

    def test_single_letter_variants_match_with_winsxs_context(self) -> None:
        for letter in "SFAZB":
            with self.subTest(letter=letter):
                path = f"/({letter}(A))/payload/../../..{WINSXS}ssss/.."
                req = request(path, f"{path} {PROBE}")
                self.assertTrue(nemesiis_path(req))
                hit = find_fixture(req)
                self.assertIsNotNone(hit)
                self.assertEqual(hit.name, "nemesiis-header")
                self.assertEqual(hit.reply.status, 200)

    def test_variant_without_winsxs_context_does_not_match(self) -> None:
        for path in (
            "/(S(A))/default.aspx",
            "/(S(A))/windows/default.aspx/",
            "/(F(A))/asp.netwebadminfiles/default.aspx/payload",
            "/(A(A))/some/page.aspx",
        ):
            with self.subTest(path=path):
                self.assertFalse(nemesiis_path(request(path)))

    def test_variant_with_winsxs_but_no_default_aspx_does_not_match(self) -> None:
        req = request("/(S(A))/windows/winsxs/amd64_example/other.aspx/")
        self.assertFalse(nemesiis_path(req))

    def test_normal_paths_do_not_match(self) -> None:
        for path in (
            "/",
            "/default.aspx",
            "/windows/winsxs/amd64_example/default.aspx/",
            "/(S(B))/windows/winsxs/amd64_example/default.aspx/",
            "/(SS(A))/windows/winsxs/amd64_example/default.aspx/",
            "/(1(A))/windows/winsxs/amd64_example/default.aspx/",
            "/shop/(s(a))/cart",
        ):
            with self.subTest(path=path):
                req = request(path, f"{path} {PROBE}")
                self.assertFalse(nemesiis_path(req))
                self.assertIsNone(find_fixture(req))


if __name__ == "__main__":
    unittest.main()
