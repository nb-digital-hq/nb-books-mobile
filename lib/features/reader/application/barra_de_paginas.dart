/// La barra de posición de un libro de páginas fijas: de 0, la primera, a 1, la última.
library;

/// La página, desde 1, en la que cae un punto de la barra.
int paginaEnBarra(double v, int paginas) =>
    paginas < 2 ? 1 : 1 + (v.clamp(0.0, 1.0) * (paginas - 1)).round();

/// El punto de la barra que le toca a una página.
double lugarEnBarra(int pagina, int paginas) =>
    paginas < 2 ? 0 : ((pagina - 1) / (paginas - 1)).clamp(0.0, 1.0);

/// A dónde se llega saltando: cerca de una punta, a la punta.
int paginaAlSaltar(int pagina, int salto, int paginas) =>
    (pagina + salto).clamp(1, paginas < 1 ? 1 : paginas);
