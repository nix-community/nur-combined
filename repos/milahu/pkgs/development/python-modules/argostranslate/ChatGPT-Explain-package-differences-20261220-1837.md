# Explain package differences

**User:** Anonymous  
**Created:** 2026/12/20 18:32:42  
**Updated:** 2026/12/20 18:33:28  
**Exported:** 2026/12/20 18:37:03  
**Link:** [<https://chatgpt.com/c/6b281139-c308-83eb-805d-c87a69d03846>](https://chatgpt.com/c/6b281139-c308-83eb-805d-c87a69d03846)

## Prompt:

12/20/2026, 6:32:44 PM

why are there 2 different \`argos-translate\` packages on pypi.org?  
  
1. \[argostranslate\](https://pypi.org/project/argostranslate/) 1.11.0  
  - pypi source dist: \[argostranslate-1.11.0.tar.gz\](https://files.pythonhosted.org/packages/7a/0c/2887de7e72805eb37dac37cdd84132691c95b5842463b634bf86000d259a/argostranslate-1.11.0.tar.gz)  
2. \[argos-translate-lt\](https://pypi.org/project/argos-translate-lt/) 1.12.1  
  - pypi source dist: \[argos_translate_lt-1.12.1.tar.gz\](https://files.pythonhosted.org/packages/6b/de/15dea665d61d53b4169922ec548d401fcdca24d67676a8917d7c65831a90/argos_translate_lt-1.12.1.tar.gz)  
  
the latest \[git tag\](https://github.com/argosopentech/argos-translate/tags) in this repo is \[v1.11.0\](https://github.com/argosopentech/argos-translate/releases/tag/v1.11.0)  
  
the diff to \`argos-translate-lt 1.12.1\` is rather small: 215 lines  
  
\<details\>  
\<summary\>  
diff: version 1.11.0 versus 1.12.1  
\</summary\>  
  
\<blockquote\>  
  
\`\`\`sh  
cd \$(mktemp -d)  
  
wget https://files.pythonhosted.org/packages/7a/0c/2887de7e72805eb37dac37cdd84132691c95b5842463b634bf86000d259a/argostranslate-1.11.0.tar.gz  
wget https://files.pythonhosted.org/packages/6b/de/15dea665d61d53b4169922ec548d401fcdca24d67676a8917d7c65831a90/argos_translate_lt-1.12.1.tar.gz  
  
tar xf argostranslate-1.11.0.tar.gz  
tar xf argos_translate_lt-1.12.1.tar.gz  
  
diff -u -r argostranslate-1.11.0/ argos_translate_lt-1.12.1/  
\`\`\`  
  
\`\`\`diff  
diff -u -r argostranslate-1.11.0/argostranslate/sbd.py argos_translate_lt-1.12.1/argostranslate/sbd.py  
--- argostranslate-1.11.0/argostranslate/sbd.py 2026-02-02 14:21:16.000000000 +0100  
+++ argos_translate_lt-1.12.1/argostranslate/sbd.py 2026-02-21 19:04:49.000000000 +0100  
@@ -9,7 +9,11 @@  
 except ImportError:  
  spacy = None  
   
-import stanza  
+try:  
+ import stanza  
+except ImportError:  
+ stanza = None  
+  
 from minisbd import SBDetect, models as minisbd_models  
   
 from argostranslate import package, settings  
@@ -138,6 +142,9 @@  
   
  def \_\_init\_\_(self, pkg: Package):  
  self.pkg = pkg  
+ if stanza is None:  
+ raise RuntimeError("Stanza is not installed. Install stanza or change ChunkType settings")  
+  
  self.stanza_lang_code = self.LANGUAGE_CODE_MAPPING.get(  
  pkg.from_code, pkg.from_code  
  )  
diff -u -r argostranslate-1.11.0/argostranslate/settings.py argos_translate_lt-1.12.1/argostranslate/settings.py  
--- argostranslate-1.11.0/argostranslate/settings.py 2026-02-02 14:21:16.000000000 +0100  
+++ argos_translate_lt-1.12.1/argostranslate/settings.py 2026-02-21 19:04:49.000000000 +0100  
@@ -159,10 +159,7 @@  
 local_package_index = data_dir / "index.json"  
   
 experimental_enabled = os.getenv("ARGOS_EXPERIMENTAL_ENABLED") in TRUE_VALUES  
-"""  
-# Legacy environment variable for sentence boundary detection  
-stanza_available = os.getenv("ARGOS_STANZA_AVAILABLE") in (TRUE_VALUES + \[None\])  
-"""  
+  
 # Supported values: "cpu" and "cuda"  
 device = get_setting("ARGOS_DEVICE_TYPE", "cpu")  
   
diff -u -r argostranslate-1.11.0/argostranslate/translate.py argos_translate_lt-1.12.1/argostranslate/translate.py  
--- argostranslate-1.11.0/argostranslate/translate.py 2026-02-02 14:21:16.000000000 +0100  
+++ argos_translate_lt-1.12.1/argostranslate/translate.py 2026-02-21 19:04:49.000000000 +0100  
@@ -164,12 +164,7 @@  
   
  Sentencizer = None  
  if settings.chunk_type in \[settings.ChunkType.ARGOSTRANSLATE, settings.ChunkType.DEFAULT\]:  
- if "stanza" in str(pkg.packaged_sbd_path):  
- Sentencizer = StanzaSentencizer  
- elif "minisbd" in str(pkg.packaged_sbd_path):  
- Sentencizer = MiniSBDSentencizer  
- else:  
- Sentencizer = MiniSBDSentencizer \# Default to MiniSBD if no stanza model is available  
+ Sentencizer = MiniSBDSentencizer \# Default to MiniSBD  
  elif settings.chunk_type == settings.ChunkType.STANZA:  
  Sentencizer = StanzaSentencizer  
  elif settings.chunk_type == settings.ChunkType.MINISBD:  
@@ -186,13 +181,15 @@  
  def hypotheses(self, input_text: str, num_hypotheses: int = 4) -\> list\[Hypothesis\]:  
  if self.translator is None:  
  model_path = str(self.pkg.package_path / "model")  
- self.translator = ctranslate2.Translator(  
- model_path,  
- device=settings.device,  
- inter_threads=settings.inter_threads,  
- intra_threads=settings.intra_threads,  
- compute_type=settings.compute_type,  
- )  
+ params = {  
+ "model_path": model_path,  
+ "device": settings.device,  
+ "inter_threads": settings.inter_threads,  
+ "intra_threads": settings.intra_threads,  
+ }  
+ if settings.compute_type != "auto":  
+ params\["compute_type"\] = settings.compute_type  
+ self.translator = ctranslate2.Translator(\*\*params)  
  paragraphs = ITranslation.split_into_paragraphs(input_text)  
  info("paragraphs:", paragraphs)  
  translated_paragraphs = \[\]  
@@ -450,46 +447,6 @@  
  \# Sentence boundary detection  
  sentences = sentencizer.split_sentences(input_text)  
  info("sentences", sentences)  
- """  
- \# Argos Translate 1.9 Sentence Boundary Detection (legacy)  
- if pkg.type == "sbd":  
- sentences = \[input_text\]  
- elif settings.stanza_available:  
- \# PJDEBUG  
- stanza_pipeline = stanza.Pipeline(  
- lang=pkg.from_code,  
- dir=str(pkg.package_path / "stanza"),  
- processors="tokenize",  
- use_gpu=settings.device == "cuda",  
- logging_level="WARNING",  
- )  
- stanza_sbd = stanza_pipeline(input_text)  
- sentences = \[sentence.text for sentence in stanza_sbd.sentences\]  
- else:  
- DEFAULT_SENTENCE_LENGTH = 250  
- sentences = \[\]  
- start_index = 0  
-  
- \# Get sbd translation  
- sbd_package = sbd.get_sbd_package()  
- assert sbd_package is not None  
- sbd_translation = PackageTranslation(None, None, sbd_package)  
-  
- while start_index \< len(input_text) - 1:  
- detected_sentence_index = sbd.detect_sentence(  
- input_text\[start_index:\], sbd_translation  
- )  
- if detected_sentence_index == -1:  
- \# Couldn't find sentence boundary  
- sbd_index = start_index + DEFAULT_SENTENCE_LENGTH  
- else:  
- sbd_index = start_index + detected_sentence_index  
- sentences.append(input_text\[start_index:sbd_index\])  
- info("start_index", start_index)  
- info("sbd_index", sbd_index)  
- info(input_text\[start_index:sbd_index\])  
- start_index = sbd_index  
- """  
   
  \# Tokenization  
  tokenized = \[pkg.tokenizer.encode(sentence) for sentence in sentences\]  
@@ -561,18 +518,7 @@  
   
  if settings.model_provider == settings.ModelProvider.OPENNMT:  
  packages = package.get_installed_packages()  
- """  
- \# Legacy sbd package search (environment-dependant)  
- \# If stanza not available filter for sbd available  
- if not settings.stanza_available:  
- sbd_packages = list(filter(lambda x: x.type == "sbd", packages))  
- sbd_available_codes = set()  
- for sbd_package in sbd_packages:  
- sbd_available_codes = sbd_available_codes.union(sbd_package.from_codes)  
- packages = list(  
- filter(lambda x: x.from_code in sbd_available_codes, packages)  
- )  
- """  
+  
  \# Filter for translate packages  
  packages = list(filter(lambda x: x.type == "translate", packages))  
   
Only in argostranslate-1.11.0/: argostranslate.egg-info  
Only in argos_translate_lt-1.12.1/: argos_translate_lt.egg-info  
diff -u -r argostranslate-1.11.0/PKG-INFO argos_translate_lt-1.12.1/PKG-INFO  
--- argostranslate-1.11.0/PKG-INFO 2026-02-02 14:23:00.289686000 +0100  
+++ argos_translate_lt-1.12.1/PKG-INFO 2026-02-21 19:05:00.381816600 +0100  
@@ -1,22 +1,36 @@  
-Metadata-Version: 2.1  
-Name: argostranslate  
-Version: 1.11.0  
+Metadata-Version: 2.4  
+Name: argos-translate-lt  
+Version: 1.12.1  
 Summary: Open-source neural machine translation library based on OpenNMT's CTranslate2  
 Home-page: https://www.argosopentech.com  
 Author: Argos Open Technologies, LLC  
 Author-email: <admin@argosopentech.com>  
-License: UNKNOWN  
 Project-URL: Website, https://www.argosopentech.com  
 Project-URL: Documentation, https://argos-translate.readthedocs.io/en/latest/  
 Project-URL: GitHub, https://github.com/argosopentech/argos-translate  
 Project-URL: Forum, https://community.libretranslate.com/c/argos-translate/5  
-Platform: UNKNOWN  
 Classifier: License :: OSI Approved :: MIT License  
 Classifier: Programming Language :: Python :: 3  
 Classifier: Development Status :: 5 - Production/Stable  
 Requires-Python: \>=3.5  
 Description-Content-Type: text/markdown  
 License-File: LICENSE  
+Requires-Dist: ctranslate2\<5,\>=4.0  
+Requires-Dist: sentencepiece\<0.3,\>=0.2.0  
+Requires-Dist: packaging  
+Requires-Dist: sacremoses\<0.2,\>=0.0.53  
+Requires-Dist: minisbd  
+Dynamic: author  
+Dynamic: author-email  
+Dynamic: classifier  
+Dynamic: description  
+Dynamic: description-content-type  
+Dynamic: home-page  
+Dynamic: license-file  
+Dynamic: project-url  
+Dynamic: requires-dist  
+Dynamic: requires-python  
+Dynamic: summary  
   
 # Argos Translate  
 \[Demo\](https://libretranslate.com) \| \[Website\](https://www.argosopentech.com) \| \[Docs\](https://argos-translate.readthedocs.io) \| \[Forum\](https://community.libretranslate.com/c/argos-translate/5) \| \[GitHub\](https://github.com/argosopentech/argos-translate) \| \[PyPI\](https://pypi.org/project/argostranslate/)  
@@ -218,5 +232,3 @@  
   
 ## License  
 Argos Translate is dual licensed under either the \[MIT License\](https://github.com/argosopentech/argos-translate/blob/master/LICENSE) or \[Creative Commons CC0\](https://creativecommons.org/share-your-work/public-domain/cc0/).  
-  
-  
diff -u -r argostranslate-1.11.0/setup.py argos_translate_lt-1.12.1/setup.py  
--- argostranslate-1.11.0/setup.py 2026-02-02 14:21:16.000000000 +0100  
+++ argos_translate_lt-1.12.1/setup.py 2026-02-21 19:04:49.000000000 +0100  
@@ -7,8 +7,8 @@  
  long_description = f.read()  
   
 setup(  
- name="argostranslate",  
- version="1.11.0",  
+ name="argos-translate-lt",  
+ version="1.12.1",  
  description="Open-source neural machine translation library based on OpenNMT's CTranslate2",  
  long_description=long_description,  
  long_description_content_type="text/markdown",  
  
\`\`\`  
  
\</blockquote\>  
  
\</details\>  
  
this git repo is different  
https://github.com/Joersion/argos-translate-lt  
  
\<details\>  
\<summary\>  
this diff is much bigger: 3000 lines  
\</summary\>  
  
\<blockquote\>  
  
\`\`\`  
cd \$(mktemp -d)  
  
git clone https://github.com/Joersion/argos-translate-lt  
wget https://files.pythonhosted.org/packages/6b/de/15dea665d61d53b4169922ec548d401fcdca24d67676a8917d7c65831a90/argos_translate_lt-1.12.1.tar.gz  
  
tar xf argos_translate_lt-1.12.1.tar.gz  
  
diff -u -r argos-translate-lt/ argos_translate_lt-1.12.1/  
\`\`\`  
  
\`\`\`  
\$ diff -u -r argos-translate-lt/ argos_translate_lt-1.12.1/ \| wc -l  
2999  
\`\`\`  
  
\</blockquote\>  
  
\</details\>  
  
via  
  
- https://github.com/LibreTranslate/argos-translate-files  
- https://github.com/LibreTranslate/argos-translate-files/blob/main/requirements.txt\\

## Response:

12/20/2026, 6:32:47 PM

> **⁨Searched⁩ ⁨⁨4⁩ websites⁩**
>
> Worked for 4s

**`argos-translate-lt` is a legitimate, intentionally created fork of `argostranslate` maintained by the LibreTranslate project.** It was created primarily to eliminate the heavyweight PyTorch and Stanza dependencies.

There is also a public discussion between the maintainers of both projects that answers almost exactly your question.

## 1. Why are there two packages?

On March 18, 2026, a NixOS package maintainer raised the same question:

- [GitHub issue \#962 – Future of the argos-translate dependency](https://github.com/LibreTranslate/LibreTranslate/issues/962?utm_source=chatgpt.com)
- [LibreTranslate forum – What's the future of the argos-translate dependency in LibreTranslate?](https://community.libretranslate.com/t/whats-the-future-of-the-argos-translate-dependency-in-libretranslate/2156?utm_source=chatgpt.com)

On March 19, 2026, `pierotofy`, the maintainer of the fork, responded:

> It’s temporary. The two are virtually the same.

He explained that the fork removes the dependency on PyTorch and Stanza to reduce download sizes and avoid PyTorch installation problems. It also incorporates an upstream fix for CTranslate2's compute type handling. ([LibreTranslate Community](https://community.libretranslate.com/t/whats-the-future-of-the-argos-translate-dependency-in-libretranslate/2156?utm_source=chatgpt.com))

On April 4, 2026, `argosopentech`, the upstream maintainer, confirmed that the compute type change had been merged and acknowledged the fork:

> Having a forked version of Argos Translate for LibreTranslate seems like a good solution for now.

He also mentioned potentially removing Stanza altogether in the future, which would make the fork unnecessary. ([LibreTranslate Community](https://community.libretranslate.com/t/whats-the-future-of-the-argos-translate-dependency-in-libretranslate/2156?utm_source=chatgpt.com))

## 2. Where is the actual source repository?

The correct repository is **not** `Joersion/argos-translate-lt`.

|  | Upstream | LibreTranslate fork |
|----|----|----|
| PyPI | [argostranslate](https://pypi.org/project/argostranslate/?utm_source=chatgpt.com) | [argos-translate-lt](https://pypi.org/project/argos-translate-lt/) |
| Version compared | `1.11.0` | `1.12.1` |
| GitHub | [argosopentech/argos-translate](https://github.com/argosopentech/argos-translate?utm_source=chatgpt.com) | [LibreTranslate/argos-translate](https://github.com/LibreTranslate/argos-translate?utm_source=chatgpt.com) |
| Python import | `argostranslate` | `argostranslate` |
| Stanza | Required | Optional |
| PyTorch dependency via Stanza | Yes | No |
| Default sentence detection | Model-dependent | MiniSBD |

The fork's PyPI metadata and README still reference the upstream repository, which explains the confusion. However, PyPI's verified publishing provenance identifies the actual repository. ([PyPI](https://pypi.org/project/argos-translate-lt/))

## 3. Verified source commit for version 1.12.1

Fortunately, the fork uses **PyPI Trusted Publishing with cryptographic attestations**.

The following information is available in the PyPI provenance section:

| Property           | Value                                      |
|--------------------|--------------------------------------------|
| PyPI maintainer    | `pierotofy`                                |
| Publisher          | GitHub Actions                             |
| Repository         | `LibreTranslate/argos-translate`           |
| Published          | February 21, 2026                          |
| Trusted Publishing | Yes                                        |
| Source commit      | `d382e538fc423aa3bb3b9e631e5806d28d1f02d8` |
| Workflow           | `publish-package.yml`                      |

Both the wheel and source distribution have verified publishing attestations. ([PyPI](https://pypi.org/project/argos-translate-lt/?utm_source=chatgpt.com))

**Direct links:**

- [Exact source commit for 1.12.1](https://github.com/LibreTranslate/argos-translate/tree/d382e538fc423aa3bb3b9e631e5806d28d1f02d8?utm_source=chatgpt.com)
- [Publishing workflow](https://github.com/LibreTranslate/argos-translate/blob/d382e538fc423aa3bb3b9e631e5806d28d1f02d8/.github/workflows/publish-package.yml?utm_source=chatgpt.com)
- [GitHub Actions publishing logs](https://github.com/LibreTranslate/argos-translate/actions/runs/22261645012/attempts/1?utm_source=chatgpt.com)
- [PyPI source distribution provenance](https://pypi.org/project/argos-translate-lt/1.12.1/?utm_source=chatgpt.com#argos_translate_lt-1.12.1.tar.gz)

The SHA-256 checksum of the source distribution is:

``` text
9029294dbd8987238ca625709742bde5fdbb738050ecfee99421357943cc5c38
```

## 4. How to reproduce the correct diff

You can repeat your comparison using the exact Git commit identified by PyPI instead of the default branch of the unrelated repository.

``` sh
cd "$(mktemp -d)"

git clone https://github.com/LibreTranslate/argos-translate.git

git -C argos-translate checkout \
    d382e538fc423aa3bb3b9e631e5806d28d1f02d8

wget https://files.pythonhosted.org/packages/6b/de/15dea665d61d53b4169922ec548d401fcdca24d67676a8917d7c65831a90/argos_translate_lt-1.12.1.tar.gz

echo '9029294dbd8987238ca625709742bde5fdbb738050ecfee99421357943cc5c38  argos_translate_lt-1.12.1.tar.gz' |
    sha256sum -c -

tar xf argos_translate_lt-1.12.1.tar.gz

diff -ur \
    argos-translate/argostranslate/ \
    argos_translate_lt-1.12.1/argostranslate/

diff -u \
    argos-translate/setup.py \
    argos_translate_lt-1.12.1/setup.py
```

Comparing only the Python source and packaging configuration avoids noise from repository-only files, CI workflows, documentation and generated distribution metadata.

I verified the publishing provenance through PyPI, but have not independently executed this diff.

## 5. What actually changed?

Your 215-line diff is consistent with the maintainers' explanation.

| Change | Purpose |
|----|----|
| Make `import stanza` optional | Allow installation without Stanza |
| Default to `MiniSBDSentencizer` | Avoid requiring PyTorch for sentence segmentation |
| Conditionally pass `compute_type` | Fix CTranslate2 compute type handling |
| Remove legacy commented-out code | Cleanup |
| Rename distribution | Allow independent publication on PyPI |
| Increase version number | Independent fork versioning |

The compute type fix is also tracked upstream in [PR \#511 – Do not set compute type](https://github.com/argosopentech/argos-translate/pull/511?utm_source=chatgpt.com).

LibreTranslate's own `pyproject.toml` explicitly pins the fork:

``` toml
"argos-translate-lt ==1.12.1",
```

So its use is deliberate. ([GitHub](https://github.com/LibreTranslate/LibreTranslate/blob/main/pyproject.toml?utm_source=chatgpt.com))

## 6. Is this a supply-chain security concern?

There is no indication from the available evidence that this is a malicious typosquatting package. The verified provenance and public statements from both maintainers establish a legitimate reason for its existence. That is not equivalent to a full security audit.

There are, however, two genuine packaging problems:

- **Misleading project metadata:** The fork should update its GitHub URL, README and installation instructions to identify itself as a LibreTranslate fork.
- **Conflicting Python namespaces:** Both distributions install files into `argostranslate/`. Pip considers them different distributions, so installing both into the same environment can overwrite files and cause problems when uninstalling either package.

**For distribution packaging (NixOS, Debian, Arch, etc.),** I would prefer using upstream `argostranslate` with the necessary downstream patches, provided compatibility is tested, rather than maintaining two independently installable packages that provide the same Python namespace.

The NixOS maintainer in the linked discussion reached essentially the same conclusion. ([LibreTranslate Community](https://community.libretranslate.com/t/whats-the-future-of-the-argos-translate-dependency-in-libretranslate/2156?utm_source=chatgpt.com))

------------------------------------------------------------------------

**Sources:**

- [What's the future of the argos-translate dependency in LibreTranslate - Argos Translate - LibreTranslate Community](https://community.libretranslate.com/t/whats-the-future-of-the-argos-translate-dependency-in-libretranslate/2156?utm_source=chatgpt.com)
- [argos-translate-lt · PyPI](https://pypi.org/project/argos-translate-lt/)
- [LibreTranslate/pyproject.toml at main · LibreTranslate/LibreTranslate · GitHub](https://github.com/LibreTranslate/LibreTranslate/blob/main/pyproject.toml?utm_source=chatgpt.com)

------------------------------------------------------------------------

Powered by [ChatGPT Exporter](https://www.chatgptexporter.com)
