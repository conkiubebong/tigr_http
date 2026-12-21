# Release a library package

The library ZIP contains the `tigr_http/` import namespace. A DaoMai Router
application module uses its own `daomai.main` package contract instead.

1. Merge reviewed source changes and run native Windows x64 and Linux x64
   regressions. Keep the commands, compiler identity and results with the change.
2. From clean `main`, archive the module namespace with `git -c core.autocrlf=false archive --format=zip -0
   --output=releases/tigr_http-vX.Y.Z.zip <source-commit> tigr_http`.
3. Add the ZIP and its `.zip.sha256` sidecar. Update `update.json` with the full
   source commit, checksum and official GitHub Release download URL. Retain
   older entries. The source tree must equal the module tree in the release
   commit.
4. Run `python scripts/verify-release-package.py --tag vX.Y.Z`, commit the
   metadata and assets, push `main`, then push an annotated version tag at that
   commit. The tag workflow checks ancestry, ZIP inventory, every source byte,
   licenses, metadata and checksum before creating the GitHub Release.
5. Download the public asset, compare SHA-256 and GitHub's asset digest, then
   run `daomai install -y tigr_http-X.Y.Z` in a fresh project and smoke-test its
   imports. Install optional socket dependencies separately as described in
   the library installation guide. Update downstream locks/catalog only after
   these checks pass.

The envelope validator is a host packaging check, not a native runtime test.
It rejects historical raw-content archive URLs: the current installer expects
a versioned GitHub Release asset and an immutable manifest at its tag.
Library entries must use `ZIP_STORED`, unencrypted portable regular paths;
default compressed `git archive` output is rejected by the installer. The
v0.4.20 post-release install exposed this packaging failure; v0.4.21 preserves
its module tree and corrects the archive format. The failed install log is
retained separately from successful installation evidence.
