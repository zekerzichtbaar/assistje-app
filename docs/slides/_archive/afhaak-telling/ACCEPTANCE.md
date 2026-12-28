# Acceptatie — afhaak-telling

De code is klaar: server (vogels3, branch `afhaak-telling`, niet gecommit) en app (`app-improvements`, niet gecommit). Volgens de
slices zijn alle checks groen; een frisse review vond niets. Niets is op een toestel of tegen een echte server getest.

- [ ] `privacy-concept.md` nakijken (teksten, DPIA, store-labels, vragen U1–U5)
- [ ] Privacyverklaring en DPIA in vogels3 bijwerken en live zetten (`privacy_updated_at`)
- [ ] Store-labels bijwerken: App Store Connect (App Privacy) en Play Console (Data safety), plus
      `ios/Runner/PrivacyInfo.xcprivacy` en `docs/store/*.md`
- [ ] Server live: vogels3 `afhaak-telling` committen, mergen, deployen (migratie draait mee); `/admin/activatie` bekijken
- [ ] App live: assistje-app `app-improvements` committen, bouwen, op een toestel aanmelden en meedoen doorlopen
- [ ] Na live: in `/admin/activatie` zien dat er app-stappen binnenkomen (iOS en Android). Komt er niets, kijk dan eerst naar het
      botfilter (`StepFlow::BOTS`, lege User-Agent wordt weggegooid) en de rate limit.
- [ ] Nagaan of de server een access-log met IP-adressen bijhoudt (dan noemen in de privacytekst).
