// Points the download buttons at the newest zips on GitHub, one for Windows and one for Mac, so a new version needs no change here.
// If GitHub does not answer, the buttons keep leading to its page with the newest release.
(async () => {
  if (matchMedia("(pointer: coarse)").matches && !matchMedia("(any-pointer: fine)").matches) {
    document.getElementById("phone").hidden = false;
  }
  try {
    const answer = await fetch("https://api.github.com/repos/0xTusr/game-design/releases/latest");
    if (!answer.ok) return;
    const release = await answer.json();
    for (const [name, links, label] of [[/^(PartyInvaders-Windows|ProjectParty)-\d.*\.zip$/, ".download", "version"], [/^PartyInvaders-Mac-.*\.zip$/, ".download-mac", "version-mac"]]) {
      const zip = release.assets.find((file) => name.test(file.name));
      if (!zip || !zip.browser_download_url.startsWith("https://github.com/0xTusr/game-design/")) continue;
      for (const link of document.querySelectorAll(links)) link.href = zip.browser_download_url;
      document.getElementById(label).textContent =
        `(version ${release.tag_name.replace(/^v/, "")}, ${Math.round(zip.size / 1e6)} MB)`;
    }
  } catch {
    // Offline or blocked: the links already work without this.
  }
})();
