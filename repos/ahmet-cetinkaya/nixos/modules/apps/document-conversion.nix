{pkgs, ...}: {
  # Document conversion and search tools: markitdown (Microsoft), pandoc
  # (universal), tesseract (OCR), ripgrep-all (content search).
  #
  # markitdown requires Python 3.14 overrides in pkgs/default.nix:
  #   - pandas-stubs: pytest parametrize(generator) fails with pytest 9
  #     (used transitively via pdfplumber → markitdown)

  environment.systemPackages = with pkgs; [
    # Microsoft markitdown — PDF, DOCX, PPTX, XLSX, images, audio → Markdown
    # Optimized for LLM/RAG pipelines (token-efficient output).
    python314Packages.markitdown

    # Pandoc — universal document converter (40+ formats)
    # Best for DOCX → Markdown; no PDF input support.
    pandoc

    # Tesseract — OCR engine (images → text)
    # Used by markitdown for image text extraction.
    tesseract

    # ripgrep-all (rga) — searches inside PDFs, Office files, e-books and
    # archives with rg syntax. markitdown reads one file; rga finds which match.
    ripgrep-all
  ];
}
