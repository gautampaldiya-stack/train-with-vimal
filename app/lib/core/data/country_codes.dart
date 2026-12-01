/// Every country's phone code (Probid 1 Dec: "sare country", any can be picked): (code, name, flag).
/// India first, then A–Z. Countries sharing a code (+1, +7, +44…) each keep their own row.
const countryCodes = <(String, String, String)>[
  ('+91', 'India', '🇮🇳'),
  ('+93', 'Afghanistan', '🇦🇫'), ('+355', 'Albania', '🇦🇱'), ('+213', 'Algeria', '🇩🇿'), ('+376', 'Andorra', '🇦🇩'),
  ('+244', 'Angola', '🇦🇴'), ('+1', 'Antigua and Barbuda', '🇦🇬'), ('+54', 'Argentina', '🇦🇷'), ('+374', 'Armenia', '🇦🇲'),
  ('+297', 'Aruba', '🇦🇼'), ('+61', 'Australia', '🇦🇺'), ('+43', 'Austria', '🇦🇹'), ('+994', 'Azerbaijan', '🇦🇿'),
  ('+1', 'Bahamas', '🇧🇸'), ('+973', 'Bahrain', '🇧🇭'), ('+880', 'Bangladesh', '🇧🇩'), ('+1', 'Barbados', '🇧🇧'),
  ('+375', 'Belarus', '🇧🇾'), ('+32', 'Belgium', '🇧🇪'), ('+501', 'Belize', '🇧🇿'), ('+229', 'Benin', '🇧🇯'),
  ('+975', 'Bhutan', '🇧🇹'), ('+591', 'Bolivia', '🇧🇴'), ('+387', 'Bosnia and Herzegovina', '🇧🇦'), ('+267', 'Botswana', '🇧🇼'),
  ('+55', 'Brazil', '🇧🇷'), ('+673', 'Brunei', '🇧🇳'), ('+359', 'Bulgaria', '🇧🇬'), ('+226', 'Burkina Faso', '🇧🇫'),
  ('+257', 'Burundi', '🇧🇮'), ('+855', 'Cambodia', '🇰🇭'), ('+237', 'Cameroon', '🇨🇲'), ('+1', 'Canada', '🇨🇦'),
  ('+238', 'Cape Verde', '🇨🇻'), ('+236', 'Central African Republic', '🇨🇫'), ('+235', 'Chad', '🇹🇩'), ('+56', 'Chile', '🇨🇱'),
  ('+86', 'China', '🇨🇳'), ('+57', 'Colombia', '🇨🇴'), ('+269', 'Comoros', '🇰🇲'), ('+242', 'Congo', '🇨🇬'),
  ('+243', 'Congo (DR)', '🇨🇩'), ('+506', 'Costa Rica', '🇨🇷'), ('+225', "Côte d'Ivoire", '🇨🇮'), ('+385', 'Croatia', '🇭🇷'),
  ('+53', 'Cuba', '🇨🇺'), ('+357', 'Cyprus', '🇨🇾'), ('+420', 'Czechia', '🇨🇿'), ('+45', 'Denmark', '🇩🇰'),
  ('+253', 'Djibouti', '🇩🇯'), ('+1', 'Dominica', '🇩🇲'), ('+1', 'Dominican Republic', '🇩🇴'), ('+593', 'Ecuador', '🇪🇨'),
  ('+20', 'Egypt', '🇪🇬'), ('+503', 'El Salvador', '🇸🇻'), ('+240', 'Equatorial Guinea', '🇬🇶'), ('+291', 'Eritrea', '🇪🇷'),
  ('+372', 'Estonia', '🇪🇪'), ('+268', 'Eswatini', '🇸🇿'), ('+251', 'Ethiopia', '🇪🇹'), ('+679', 'Fiji', '🇫🇯'),
  ('+358', 'Finland', '🇫🇮'), ('+33', 'France', '🇫🇷'), ('+241', 'Gabon', '🇬🇦'), ('+220', 'Gambia', '🇬🇲'),
  ('+995', 'Georgia', '🇬🇪'), ('+49', 'Germany', '🇩🇪'), ('+233', 'Ghana', '🇬🇭'), ('+30', 'Greece', '🇬🇷'),
  ('+1', 'Grenada', '🇬🇩'), ('+502', 'Guatemala', '🇬🇹'), ('+224', 'Guinea', '🇬🇳'), ('+245', 'Guinea-Bissau', '🇬🇼'),
  ('+592', 'Guyana', '🇬🇾'), ('+509', 'Haiti', '🇭🇹'), ('+504', 'Honduras', '🇭🇳'), ('+852', 'Hong Kong', '🇭🇰'),
  ('+36', 'Hungary', '🇭🇺'), ('+354', 'Iceland', '🇮🇸'), ('+62', 'Indonesia', '🇮🇩'), ('+98', 'Iran', '🇮🇷'),
  ('+964', 'Iraq', '🇮🇶'), ('+353', 'Ireland', '🇮🇪'), ('+972', 'Israel', '🇮🇱'), ('+39', 'Italy', '🇮🇹'),
  ('+1', 'Jamaica', '🇯🇲'), ('+81', 'Japan', '🇯🇵'), ('+962', 'Jordan', '🇯🇴'), ('+7', 'Kazakhstan', '🇰🇿'),
  ('+254', 'Kenya', '🇰🇪'), ('+686', 'Kiribati', '🇰🇮'), ('+383', 'Kosovo', '🇽🇰'), ('+965', 'Kuwait', '🇰🇼'),
  ('+996', 'Kyrgyzstan', '🇰🇬'), ('+856', 'Laos', '🇱🇦'), ('+371', 'Latvia', '🇱🇻'), ('+961', 'Lebanon', '🇱🇧'),
  ('+266', 'Lesotho', '🇱🇸'), ('+231', 'Liberia', '🇱🇷'), ('+218', 'Libya', '🇱🇾'), ('+423', 'Liechtenstein', '🇱🇮'),
  ('+370', 'Lithuania', '🇱🇹'), ('+352', 'Luxembourg', '🇱🇺'), ('+853', 'Macau', '🇲🇴'), ('+261', 'Madagascar', '🇲🇬'),
  ('+265', 'Malawi', '🇲🇼'), ('+60', 'Malaysia', '🇲🇾'), ('+960', 'Maldives', '🇲🇻'), ('+223', 'Mali', '🇲🇱'),
  ('+356', 'Malta', '🇲🇹'), ('+692', 'Marshall Islands', '🇲🇭'), ('+222', 'Mauritania', '🇲🇷'), ('+230', 'Mauritius', '🇲🇺'),
  ('+52', 'Mexico', '🇲🇽'), ('+691', 'Micronesia', '🇫🇲'), ('+373', 'Moldova', '🇲🇩'), ('+377', 'Monaco', '🇲🇨'),
  ('+976', 'Mongolia', '🇲🇳'), ('+382', 'Montenegro', '🇲🇪'), ('+212', 'Morocco', '🇲🇦'), ('+258', 'Mozambique', '🇲🇿'),
  ('+95', 'Myanmar', '🇲🇲'), ('+264', 'Namibia', '🇳🇦'), ('+674', 'Nauru', '🇳🇷'), ('+977', 'Nepal', '🇳🇵'),
  ('+31', 'Netherlands', '🇳🇱'), ('+64', 'New Zealand', '🇳🇿'), ('+505', 'Nicaragua', '🇳🇮'), ('+227', 'Niger', '🇳🇪'),
  ('+234', 'Nigeria', '🇳🇬'), ('+850', 'North Korea', '🇰🇵'), ('+389', 'North Macedonia', '🇲🇰'), ('+47', 'Norway', '🇳🇴'),
  ('+968', 'Oman', '🇴🇲'), ('+92', 'Pakistan', '🇵🇰'), ('+680', 'Palau', '🇵🇼'), ('+970', 'Palestine', '🇵🇸'),
  ('+507', 'Panama', '🇵🇦'), ('+675', 'Papua New Guinea', '🇵🇬'), ('+595', 'Paraguay', '🇵🇾'), ('+51', 'Peru', '🇵🇪'),
  ('+63', 'Philippines', '🇵🇭'), ('+48', 'Poland', '🇵🇱'), ('+351', 'Portugal', '🇵🇹'), ('+1', 'Puerto Rico', '🇵🇷'),
  ('+974', 'Qatar', '🇶🇦'), ('+40', 'Romania', '🇷🇴'), ('+7', 'Russia', '🇷🇺'), ('+250', 'Rwanda', '🇷🇼'),
  ('+1', 'Saint Kitts and Nevis', '🇰🇳'), ('+1', 'Saint Lucia', '🇱🇨'), ('+1', 'Saint Vincent and the Grenadines', '🇻🇨'),
  ('+685', 'Samoa', '🇼🇸'), ('+378', 'San Marino', '🇸🇲'), ('+239', 'São Tomé and Príncipe', '🇸🇹'), ('+966', 'Saudi Arabia', '🇸🇦'),
  ('+221', 'Senegal', '🇸🇳'), ('+381', 'Serbia', '🇷🇸'), ('+248', 'Seychelles', '🇸🇨'), ('+232', 'Sierra Leone', '🇸🇱'),
  ('+65', 'Singapore', '🇸🇬'), ('+421', 'Slovakia', '🇸🇰'), ('+386', 'Slovenia', '🇸🇮'), ('+677', 'Solomon Islands', '🇸🇧'),
  ('+252', 'Somalia', '🇸🇴'), ('+27', 'South Africa', '🇿🇦'), ('+82', 'South Korea', '🇰🇷'), ('+211', 'South Sudan', '🇸🇸'),
  ('+34', 'Spain', '🇪🇸'), ('+94', 'Sri Lanka', '🇱🇰'), ('+249', 'Sudan', '🇸🇩'), ('+597', 'Suriname', '🇸🇷'),
  ('+46', 'Sweden', '🇸🇪'), ('+41', 'Switzerland', '🇨🇭'), ('+963', 'Syria', '🇸🇾'), ('+886', 'Taiwan', '🇹🇼'),
  ('+992', 'Tajikistan', '🇹🇯'), ('+255', 'Tanzania', '🇹🇿'), ('+66', 'Thailand', '🇹🇭'), ('+670', 'Timor-Leste', '🇹🇱'),
  ('+228', 'Togo', '🇹🇬'), ('+676', 'Tonga', '🇹🇴'), ('+1', 'Trinidad and Tobago', '🇹🇹'), ('+216', 'Tunisia', '🇹🇳'),
  ('+90', 'Turkey', '🇹🇷'), ('+993', 'Turkmenistan', '🇹🇲'), ('+688', 'Tuvalu', '🇹🇻'), ('+256', 'Uganda', '🇺🇬'),
  ('+380', 'Ukraine', '🇺🇦'), ('+971', 'United Arab Emirates', '🇦🇪'), ('+44', 'United Kingdom', '🇬🇧'), ('+1', 'United States', '🇺🇸'),
  ('+598', 'Uruguay', '🇺🇾'), ('+998', 'Uzbekistan', '🇺🇿'), ('+678', 'Vanuatu', '🇻🇺'), ('+379', 'Vatican City', '🇻🇦'),
  ('+58', 'Venezuela', '🇻🇪'), ('+84', 'Vietnam', '🇻🇳'), ('+967', 'Yemen', '🇾🇪'), ('+260', 'Zambia', '🇿🇲'),
  ('+263', 'Zimbabwe', '🇿🇼'),
];

/// "🇮🇳 +91 India" for a code; the first country with it (+1 → Antigua… is avoided: USA for +1, UK for +44).
(String, String, String) countryOf(String code) {
  const prefer = {'+1': 'United States', '+7': 'Russia', '+44': 'United Kingdom'};
  final all = countryCodes.where((c) => c.$1 == code);
  if (all.isEmpty) return (code, '', '🌐');
  return all.firstWhere((c) => c.$2 == prefer[code], orElse: () => all.first);
}

/// Digits after the code a mobile number has, by code (Probid 1 Dec: each country's own field); others 6–13.
const phoneDigits = <String, (int, int)>{
  '+91': (10, 10),
  '+1': (10, 10),
  '+44': (10, 10),
  '+971': (9, 9),
  '+61': (9, 9),
  '+65': (8, 8),
  '+966': (9, 9),
  '+974': (8, 8),
  '+965': (8, 8),
  '+968': (8, 8),
  '+973': (8, 8),
  '+977': (10, 10),
  '+880': (10, 10),
  '+92': (10, 10),
  '+94': (9, 9),
  '+86': (11, 11),
  '+81': (10, 10),
  '+82': (9, 10),
  '+49': (10, 11),
  '+33': (9, 9),
  '+39': (9, 10),
  '+34': (9, 9),
  '+7': (10, 10),
  '+27': (9, 9),
  '+234': (10, 10),
  '+254': (9, 9),
  '+60': (9, 10),
  '+62': (9, 12),
  '+63': (10, 10),
  '+66': (9, 9),
  '+84': (9, 9),
  '+64': (8, 10),
  '+353': (9, 9),
  '+31': (9, 9),
  '+41': (9, 9),
  '+46': (7, 9),
  '+55': (10, 11),
  '+52': (10, 10),
  '+20': (10, 10),
  '+90': (10, 10),
  '+98': (10, 10),
};

(int, int) phoneDigitsOf(String code) => phoneDigits[code] ?? (6, 13);

/// "10-digit mobile number", "9–10 digit number", "Phone number".
String phoneHint(String code) {
  final d = phoneDigits[code];
  if (d == null) return 'Phone number';
  return d.$1 == d.$2 ? '${d.$1}-digit mobile number' : '${d.$1}–${d.$2} digit mobile number';
}
