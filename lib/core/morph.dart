import 'dart:math' as math;
import 'dart:ui' show lerpDouble;

import 'package:flutter/material.dart';

import 'tema.dart';

Duration duracaoDoMorph(BuildContext context, int milissegundos) =>
    MediaQuery.disableAnimationsOf(context)
    ? Duration.zero
    : Duration(milliseconds: milissegundos);

Rect? retanguloDe(BuildContext context) {
  final RenderObject? caixa = context.findRenderObject();
  final RenderObject? tela = Navigator.of(context).context.findRenderObject();
  if (caixa is! RenderBox || tela is! RenderBox || !caixa.hasSize) return null;
  return caixa.localToGlobal(Offset.zero, ancestor: tela) & caixa.size;
}

class RotaMorfica<T> extends PageRouteBuilder<T> {
  static const double _raioInicial = 28;
  static const Size _gota = Size(160, 60);

  RotaMorfica({
    required WidgetBuilder builder,
    required Duration duracao,
    Rect? origem,
  }) : super(
         transitionDuration: duracao,
         reverseTransitionDuration: duracao * 0.8,
         pageBuilder: (context, _, _) => builder(context),
         transitionsBuilder: (context, animacao, _, child) => ClipRRect(
           clipper: _RecorteMorfico(animacao, origem),
           child: FadeTransition(
             opacity: CurvedAnimation(
               parent: animacao,
               curve: const Interval(0, 0.35, curve: Curves.easeOut),
             ),
             child: child,
           ),
         ),
       );

  static RRect recorte(Size tela, Rect? origem, double t) {
    final Rect inicio = origem == null || origem.height > tela.height / 2
        ? Rect.fromCenter(
            center: tela.center(Offset.zero),
            width: _gota.width,
            height: _gota.height,
          )
        : origem;
    final double horizontal = Curves.easeOutCubic.transform(t);
    final double vertical = Curves.easeInOutCubic.transform(t);
    final double raio =
        _raioInicial * (1 - vertical) + 40 * math.sin(math.pi * t);
    return RRect.fromLTRBR(
      lerpDouble(inicio.left, 0, horizontal)!,
      lerpDouble(inicio.top, 0, vertical)!,
      lerpDouble(inicio.right, tela.width, horizontal)!,
      lerpDouble(inicio.bottom, tela.height, vertical)!,
      Radius.circular(math.max(0, raio)),
    );
  }
}

class _RecorteMorfico extends CustomClipper<RRect> {
  final Animation<double> animacao;
  final Rect? origem;

  _RecorteMorfico(this.animacao, this.origem) : super(reclip: animacao);

  @override
  RRect getClip(Size size) => animacao.isCompleted
      ? RRect.fromRectAndRadius(Offset.zero & size, Radius.zero)
      : RotaMorfica.recorte(size, origem, animacao.value);

  @override
  bool shouldReclip(_RecorteMorfico old) =>
      old.animacao != animacao || old.origem != origem;
}

class SurgimentoLiquido extends StatelessWidget {
  final Alignment alinhamento;
  final Widget child;

  const SurgimentoLiquido({
    super.key,
    this.alinhamento = Alignment.center,
    required this.child,
  });

  @override
  Widget build(BuildContext context) {
    final Animation<double>? animacao = ModalRoute.of(context)?.animation;
    if (animacao == null || MediaQuery.disableAnimationsOf(context)) {
      return child;
    }
    return AnimatedBuilder(
      animation: animacao,
      child: child,
      builder: (context, child) {
        final double t = animacao.value;
        final double largura = lerpDouble(
          0.72,
          1,
          Curves.easeOutCubic.transform(t),
        )!;
        final double altura = lerpDouble(
          0.86,
          1,
          Curves.easeOutBack.transform(t),
        )!;
        return Transform(
          alignment: alinhamento,
          transform: Matrix4.diagonal3Values(largura, altura, 1),
          child: child,
        );
      },
    );
  }
}

class Elastico extends StatelessWidget {
  final bool pressionado;
  final Widget child;

  const Elastico({super.key, required this.pressionado, required this.child});

  @override
  Widget build(BuildContext context) {
    return TweenAnimationBuilder<double>(
      tween: Tween(end: pressionado ? 1 : 0),
      duration: duracaoDoMorph(context, pressionado ? 120 : 420),
      curve: pressionado ? Curves.easeOut : Curves.easeOutBack,
      child: child,
      builder: (context, t, child) => Transform(
        alignment: Alignment.center,
        transform: Matrix4.diagonal3Values(1 + 0.01 * t, 1 - 0.05 * t, 1),
        child: child,
      ),
    );
  }
}

class ToqueElastico extends StatefulWidget {
  final Widget child;

  const ToqueElastico({super.key, required this.child});

  @override
  State<ToqueElastico> createState() => _ToqueElasticoState();
}

class _ToqueElasticoState extends State<ToqueElastico> {
  bool _pressionado = false;

  void _definir(bool valor) {
    if (valor != _pressionado) setState(() => _pressionado = valor);
  }

  @override
  Widget build(BuildContext context) {
    return Listener(
      onPointerDown: (_) => _definir(true),
      onPointerUp: (_) => _definir(false),
      onPointerCancel: (_) => _definir(false),
      child: Elastico(pressionado: _pressionado, child: widget.child),
    );
  }
}

class ValorFluido extends StatelessWidget {
  final double valor;
  final Widget Function(BuildContext context, double valor) builder;

  const ValorFluido({super.key, required this.valor, required this.builder});

  @override
  Widget build(BuildContext context) {
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: valor),
      duration: duracaoDoMorph(context, 700),
      curve: Curves.easeOutCubic,
      builder: (context, v, _) => builder(context, v),
    );
  }
}

class IconeMorfico extends StatelessWidget {
  final IconData icone;
  final Color cor;
  final double tamanho;

  const IconeMorfico({
    super.key,
    required this.icone,
    required this.cor,
    required this.tamanho,
  });

  @override
  Widget build(BuildContext context) {
    return AnimatedSwitcher(
      duration: duracaoDoMorph(context, 320),
      switchInCurve: Curves.easeOutBack,
      switchOutCurve: Curves.easeIn,
      transitionBuilder: (child, animacao) =>
          ScaleTransition(scale: animacao, child: child),
      child: Icon(icone, key: ValueKey(icone), color: cor, size: tamanho),
    );
  }
}

class BolhaLiquida extends StatefulWidget {
  final int posicao;
  final int total;

  const BolhaLiquida({super.key, required this.posicao, required this.total});

  @override
  State<BolhaLiquida> createState() => _BolhaLiquidaState();
}

class _BolhaLiquidaState extends State<BolhaLiquida>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controle = AnimationController(
    vsync: this,
    value: 1,
  );
  late (double, double) _origem = _destino;

  (double, double) get _destino =>
      (widget.posicao / widget.total, (widget.posicao + 1) / widget.total);

  (double, double) get _bordas =>
      bordasDaBolha(_origem, _destino, _controle.value);

  @override
  void didUpdateWidget(BolhaLiquida old) {
    super.didUpdateWidget(old);
    if (old.posicao == widget.posicao && old.total == widget.total) return;
    _origem = bordasDaBolha(_origem, (
      old.posicao / old.total,
      (old.posicao + 1) / old.total,
    ), _controle.value);
    _controle
      ..duration = duracaoDoMorph(context, 520)
      ..forward(from: 0);
  }

  @override
  void dispose() {
    _controle.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = context.cores;
    return RepaintBoundary(
      child: AnimatedBuilder(
        animation: _controle,
        builder: (context, _) => CustomPaint(
          painter: _PintorDaBolha(
            bordas: _bordas,
            repouso: 1 / widget.total,
            cor: c.destaque.withValues(alpha: 0.2),
            brilho: c.brilhoDaBorda,
          ),
        ),
      ),
    );
  }
}

(double, double) bordasDaBolha(
  (double, double) origem,
  (double, double) destino,
  double t,
) {
  final double frente = Curves.easeOutCubic.transform(
    (t / 0.7).clamp(0.0, 1.0),
  );
  final double cauda = Curves.easeInOutCubic.transform(t);
  final bool paraDireita = destino.$1 >= origem.$1;
  return (
    lerpDouble(origem.$1, destino.$1, paraDireita ? cauda : frente)!,
    lerpDouble(origem.$2, destino.$2, paraDireita ? frente : cauda)!,
  );
}

class _PintorDaBolha extends CustomPainter {
  final (double, double) bordas;
  final double repouso;
  final Color cor;
  final Color brilho;

  const _PintorDaBolha({
    required this.bordas,
    required this.repouso,
    required this.cor,
    required this.brilho,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final double esquerda = bordas.$1 * size.width;
    final double direita = bordas.$2 * size.width;
    final double esticada = ((bordas.$2 - bordas.$1) / repouso - 1).clamp(0, 1);
    final Rect area = Rect.fromLTRB(esquerda, 0, direita, size.height);
    final Path forma = _forma(area, esticada);
    canvas
      ..drawPath(forma, Paint()..color = cor)
      ..drawPath(
        forma,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.2
          ..shader = LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [
              brilho,
              brilho.withValues(alpha: 0),
              brilho.withValues(alpha: brilho.a * 0.6),
            ],
          ).createShader(area),
      );
  }

  Path _forma(Rect r, double esticada) {
    final double raio = math.min(r.height, r.width) / 2;
    final double cintura = r.height * 0.42 * esticada;
    final Radius canto = Radius.circular(raio);
    final double inicio = r.left + raio;
    final double fim = r.right - raio;
    final double meio = r.center.dx;
    return Path()
      ..moveTo(inicio, r.top)
      ..quadraticBezierTo(meio, r.top + cintura, fim, r.top)
      ..arcToPoint(Offset(r.right, r.top + raio), radius: canto)
      ..lineTo(r.right, r.bottom - raio)
      ..arcToPoint(Offset(fim, r.bottom), radius: canto)
      ..quadraticBezierTo(meio, r.bottom - cintura, inicio, r.bottom)
      ..arcToPoint(Offset(r.left, r.bottom - raio), radius: canto)
      ..lineTo(r.left, r.top + raio)
      ..arcToPoint(Offset(inicio, r.top), radius: canto)
      ..close();
  }

  @override
  bool shouldRepaint(_PintorDaBolha old) =>
      old.bordas != bordas || old.cor != cor || old.brilho != brilho;
}

class GotaViva extends StatefulWidget {
  final Color cor;
  final double tamanho;
  final Widget child;

  const GotaViva({
    super.key,
    required this.cor,
    required this.tamanho,
    required this.child,
  });

  @override
  State<GotaViva> createState() => _GotaVivaState();
}

class _GotaVivaState extends State<GotaViva>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controle = AnimationController(
    vsync: this,
    duration: const Duration(seconds: 5),
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (MediaQuery.disableAnimationsOf(context)) {
      _controle.stop();
    } else if (!_controle.isAnimating) {
      _controle.repeat();
    }
  }

  @override
  void dispose() {
    _controle.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return RepaintBoundary(
      child: SizedBox.square(
        dimension: widget.tamanho,
        child: CustomPaint(
          painter: _PintorDaGota(_controle, widget.cor),
          child: Center(child: widget.child),
        ),
      ),
    );
  }
}

class _PintorDaGota extends CustomPainter {
  static const int _pontos = 8;

  final Animation<double> fase;
  final Color cor;

  _PintorDaGota(this.fase, this.cor) : super(repaint: fase);

  @override
  void paint(Canvas canvas, Size size) {
    final double giro = fase.value * 2 * math.pi;
    canvas
      ..drawPath(
        _contorno(size, giro, 0.09),
        Paint()..color = cor.withValues(alpha: 0.16),
      )
      ..drawPath(
        _contorno(size, -giro + 1.3, 0.07, escala: 0.86),
        Paint()..color = cor.withValues(alpha: 0.2),
      );
  }

  Path _contorno(
    Size size,
    double giro,
    double amplitude, {
    double escala = 1,
  }) {
    final Offset centro = size.center(Offset.zero);
    final double base = size.shortestSide / 2 * escala / (1 + amplitude);
    final List<Offset> pontos = [
      for (int i = 0; i < _pontos; i++)
        centro +
            Offset.fromDirection(
              i * 2 * math.pi / _pontos,
              base *
                  (1 +
                      amplitude *
                          (math.sin(giro + i * 2.4) +
                              math.sin(giro + i * 1.6)) /
                          2),
            ),
    ];
    final Offset partida = Offset.lerp(pontos.last, pontos.first, 0.5)!;
    final Path contorno = Path()..moveTo(partida.dx, partida.dy);
    for (int i = 0; i < _pontos; i++) {
      final Offset fim = Offset.lerp(
        pontos[i],
        pontos[(i + 1) % _pontos],
        0.5,
      )!;
      contorno.quadraticBezierTo(pontos[i].dx, pontos[i].dy, fim.dx, fim.dy);
    }
    return contorno..close();
  }

  @override
  bool shouldRepaint(_PintorDaGota old) => old.cor != cor;
}
