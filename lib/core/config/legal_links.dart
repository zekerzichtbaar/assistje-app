/// De juridische pagina's die de app opent. Eén plek, zodat Profiel en de
/// instellingen niet elk hun eigen (en dan verschillende) adres hebben.
///
/// De privacyverklaring staat op de site (dat adres staat ook in de
/// winkelvermeldingen). Account verwijderen is een pagina van het platform
/// zelf, op `login.`: op `assistje.nl` bestaat hij niet.
abstract final class LegalLinks {
  static final Uri privacy = Uri.parse('https://assistje.nl/privacy');
  static final Uri accountDeletion = Uri.parse(
    'https://login.assistje.nl/account-verwijderen',
  );
}
