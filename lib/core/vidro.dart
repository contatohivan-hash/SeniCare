import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';

import 'tema.dart';

class LenteDeVidro {
  LenteDeVidro._();

  static ui.FragmentProgram? _programa;

  static Future<void> carregar() async {
    if (!ui.ImageFilter.isShaderFilterSupported) return;
    try {
      _programa = await ui.FragmentProgram.fromAsset(
        'shaders/vidro_liquido.frag',
      );
    } on Object {
      _programa = null;
    }
  }

  static ui.FragmentShader? _criar() => _programa?.fragmentShader();
}

class VidroLiquido extends StatelessWidget {
  final Widget child;
  final BorderRadius raio;
  final Color? cor;

  const VidroLiquido({
    super.key,
    required this.child,
    this.raio = const BorderRadius.all(Radius.circular(32)),
    this.cor,
  });

  @override
  Widget build(BuildContext context) {
    final c = context.cores;
    final bool altoContraste = MediaQuery.highContrastOf(context);
    final Color tinta = cor ?? c.vidroFlutuante;
    return DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: raio,
        boxShadow: [
          BoxShadow(
            color: c.sombra ?? const Color(0x3D000000),
            blurRadius: 18,
            blurStyle: BlurStyle.outer,
          ),
        ],
      ),
      child: CustomPaint(
        foregroundPainter: PintorAresta(
          raio: raio,
          borda: c.borda.withValues(alpha: c.borda.a * 0.6),
          brilho: c.brilhoDaBorda,
        ),
        child: ClipRRect(
          borderRadius: raio,
          child: _Refracao(
            raio: raio.topLeft.x,
            densidade: MediaQuery.devicePixelRatioOf(context),
            child: ColoredBox(
              color: altoContraste ? c.janela : tinta,
              child: Material(type: MaterialType.transparency, child: child),
            ),
          ),
        ),
      ),
    );
  }
}

class _Refracao extends SingleChildRenderObjectWidget {
  final double raio;
  final double densidade;

  const _Refracao({
    required this.raio,
    required this.densidade,
    required super.child,
  });

  @override
  RenderObject createRenderObject(BuildContext context) =>
      _RenderRefracao(raio, densidade);

  @override
  void updateRenderObject(BuildContext context, _RenderRefracao render) {
    render.configurar(raio, densidade);
  }
}

class _RenderRefracao extends RenderProxyBox {
  _RenderRefracao(this._raio, this._densidade);

  static const double _larguraDaBorda = 16;
  static const double _desfoque = 9;
  static final ui.ImageFilter _reserva = ui.ImageFilter.blur(
    sigmaX: 14,
    sigmaY: 14,
  );

  double _raio;
  double _densidade;
  ui.FragmentShader? _shader;

  void configurar(double raio, double densidade) {
    if (raio == _raio && densidade == _densidade) return;
    _raio = raio;
    _densidade = densidade;
    markNeedsPaint();
  }

  @override
  bool get alwaysNeedsCompositing => child != null;

  ui.ImageFilter _filtro() {
    final ui.FragmentShader? shader = _shader ??= LenteDeVidro._criar();
    if (shader == null) return _reserva;
    final Rect area = MatrixUtils.transformRect(
      getTransformTo(null),
      Offset.zero & size,
    );
    shader
      ..setFloat(2, area.left * _densidade)
      ..setFloat(3, area.top * _densidade)
      ..setFloat(4, area.width * _densidade)
      ..setFloat(5, area.height * _densidade)
      ..setFloat(6, math.min(_raio, size.shortestSide / 2) * _densidade)
      ..setFloat(7, _larguraDaBorda * _densidade)
      ..setFloat(8, _desfoque * _densidade);
    return ui.ImageFilter.shader(shader);
  }

  @override
  void paint(PaintingContext context, Offset offset) {
    if (child == null) return;
    final BackdropFilterLayer camada =
        (layer as BackdropFilterLayer?) ?? BackdropFilterLayer();
    camada.filter = _filtro();
    layer = camada;
    context.pushLayer(camada, super.paint, offset);
  }

  @override
  void dispose() {
    _shader?.dispose();
    super.dispose();
  }
}

class PintorAresta extends CustomPainter {
  final BorderRadius raio;
  final Color borda;
  final Color brilho;

  const PintorAresta({
    required this.raio,
    required this.borda,
    required this.brilho,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final Rect area = Offset.zero & size;
    final RRect contorno = raio.toRRect(area).deflate(0.6);
    canvas.drawRRect(
      contorno,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.2
        ..color = borda,
    );
    canvas.drawRRect(
      contorno.deflate(1.3),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.4
        ..shader = LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            brilho,
            brilho.withValues(alpha: 0),
            brilho.withValues(alpha: 0),
            brilho.withValues(alpha: brilho.a * 0.6),
          ],
          stops: const [0, 0.4, 0.7, 1],
        ).createShader(area),
    );
  }

  @override
  bool shouldRepaint(PintorAresta old) =>
      old.borda != borda || old.brilho != brilho || old.raio != raio;
}

class PintorDoFundo extends CustomPainter {
  final CoresSeniCare cores;

  const PintorDoFundo(this.cores);

  @override
  void paint(Canvas canvas, Size size) {
    final Rect area = Offset.zero & size;
    canvas.drawRect(
      area,
      Paint()..shader = cores.fundoGradiente.createShader(area),
    );
    canvas.clipRect(area);
    for (final ManchaDeLuz m in cores.manchas) {
      final Offset centro = Offset(size.width * m.x, size.height * m.y);
      final double raio = size.shortestSide * m.raio;
      canvas.drawCircle(
        centro,
        raio,
        Paint()
          ..shader = ui.Gradient.radial(centro, raio, [
            m.cor,
            m.cor.withValues(alpha: 0),
          ]),
      );
    }
  }

  @override
  bool shouldRepaint(PintorDoFundo old) => old.cores != cores;
}
