/// De juridische pagina's die de app opent. Eén plek, zodat Profiel en de
/// instellingen niet elk hun eigen (en dan verschillende) adres hebben.
///
/// Allebei pagina's van het platform zelf, op `login.`. De privacyverklaring
/// op `assistje.nl/privacy` (die in de winkelvermeldingen staat) is een
/// samenvatting die hiernaar verwijst; de app opent meteen de volledige, zodat
/// er één bron is voor wat de app doet.
abstract final class LegalLinks {
  static final Uri privacy = Uri.parse('https://login.assistje.nl/privacy');
  static final Uri terms = Uri.parse('https://assistje.nl/voorwaarden');
  static final Uri accountDeletion = Uri.parse(
    'https://login.assistje.nl/account-verwijderen',
  );
}
