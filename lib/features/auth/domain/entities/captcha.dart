class Captcha {
  final String imageBase64;
  final String ticket;

  const Captcha({required this.imageBase64, required this.ticket});

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is Captcha &&
          runtimeType == other.runtimeType &&
          imageBase64 == other.imageBase64 &&
          ticket == other.ticket;

  @override
  int get hashCode => imageBase64.hashCode ^ ticket.hashCode;

  @override
  String toString() => 'Captcha(ticket: $ticket, imageBase64: ${imageBase64.substring(0, imageBase64.length > 30 ? 30 : imageBase64.length)}...)';
}
