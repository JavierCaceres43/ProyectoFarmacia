export class HttpError extends Error {
  constructor(status, mensaje, codigo = null) {
    super(mensaje);
    this.name = 'HttpError';
    this.status = status;
    this.codigo = codigo;
  }
}
