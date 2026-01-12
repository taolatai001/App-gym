import 'package:intl/intl.dart';

class Fmt {
  static final _money =
      NumberFormat.currency(locale: 'vi_VN', symbol: '₫');
  static final _dt =
      DateFormat('dd/MM/yyyy HH:mm');
  static final _date =
      DateFormat('dd/MM/yyyy');

  static String money(num v) => _money.format(v);
  static String dt(DateTime d) => _dt.format(d);
  static String date(DateTime d) => _date.format(d);
}

