/// Contactos oficiales de emergencia y asistencia turística en Cusco.
class ContactoEmergencia {
  final String nombre;
  final String telefono;
  final String detalle;

  const ContactoEmergencia({
    required this.nombre,
    required this.telefono,
    required this.detalle,
  });
}

class EmergenciaCusco {
  EmergenciaCusco._();

  static const List<ContactoEmergencia> contactos = [
    ContactoEmergencia(
      nombre: 'POLTUR Cusco (Policía de Turismo)',
      telefono: '(084) 235-123',
      detalle: 'Atención bilingüe al turista · Calle Palacio / Plaza de Armas (24h)',
    ),
    ContactoEmergencia(
      nombre: 'Emergencias Policía Nacional',
      telefono: '105',
      detalle: 'Central de emergencias policiales (24h)',
    ),
    ContactoEmergencia(
      nombre: 'SAMU (Urgencias Médicas)',
      telefono: '106',
      detalle: 'Atención prehospitalaria y ambulancias en centro histórico',
    ),
    ContactoEmergencia(
      nombre: 'Cuerpo General de Bomberos',
      telefono: '116',
      detalle: 'Rescate, incendios y emergencias médicas',
    ),
    ContactoEmergencia(
      nombre: 'Serenazgo Municipal del Cusco',
      telefono: '(084) 222-222',
      detalle: 'Patrullaje urbano y seguridad ciudadana en calles patrimoniales',
    ),
  ];
}
