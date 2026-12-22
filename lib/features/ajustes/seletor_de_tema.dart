import 'package:flutter/material.dart';

import '../../core/morph.dart';
import '../../core/preferencias.dart';
import '../../core/tema.dart';
import '../../core/vidro.dart';

class SeletorDeTema extends StatelessWidget {
  static const double _espaco = 12;
  static const double _larguraParaUmaLinha = 520;

  final TemaApp selecionado;
  final ValueChanged<TemaApp> aoEscolher;

  const SeletorDeTema({
    super.key,
    required this.selecionado,
    required this.aoEscolher,
  });

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, limites) {
        final int colunas = limites.maxWidth >= _larguraParaUmaLinha
            ? TemaApp.values.length
            : 2;
        final double largura =
            (limites.maxWidth - _espaco * (colunas - 1)) / colunas;
        return Wrap(
          spacing: _espaco,
          runSpacing: _espaco,
          children: [
            for (final tema in TemaApp.values)
              SizedBox(
                width: largura.floorToDouble(),
                child: _MiniaturaDoTema(
                  tema: tema,
                  selecionado: tema == selecionado,
                  onTap: () => aoEscolher(tema),
                ),
              ),
          ],
        );
      },
    );
  }
}

class _MiniaturaDoTema extends StatelessWidget {
  static const double _raio = 24;

  final TemaApp tema;
  final bool selecionado;
  final VoidCallback onTap;

  const _MiniaturaDoTema({
    required this.tema,
    required this.selecionado,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final c = context.cores;
    final CoresSeniCare previa = coresDoTema(tema);
    return Semantics(
      selected: selecionado,
      button: true,
      label: 'Tema ${tema.rotulo}',
      excludeSemantics: true,
      onTap: onTap,
      child: AnimatedContainer(
        duration: duracaoDoMorph(context, 420),
        curve: Curves.easeOutCubic,
        padding: const EdgeInsets.all(4),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(_raio + 4),
          border: Border.all(
            width: 3,
            color: selecionado ? c.destaque : Colors.transparent,
          ),
        ),
        child: ToqueElastico(
          child: ClipRRect(
            borderRadius: BorderRadius.circular(_raio),
            child: CustomPaint(
              painter: PintorDoFundo(previa),
              foregroundPainter: PintorAresta(
                raio: BorderRadius.circular(_raio),
                borda: c.bordaControle,
                brilho: previa.brilhoDaBorda,
              ),
              child: Material(
                type: MaterialType.transparency,
                child: InkWell(
                  onTap: onTap,
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(12, 12, 12, 10),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        _CartaoDeExemplo(cores: previa),
                        const SizedBox(height: 10),
                        Row(
                          children: [
                            Expanded(
                              child: FittedBox(
                                fit: BoxFit.scaleDown,
                                alignment: Alignment.centerLeft,
                                child: Text(
                                  tema.rotulo,
                                  maxLines: 1,
                                  style: context.textos.titleSmall?.copyWith(
                                    color: previa.texto,
                                  ),
                                ),
                              ),
                            ),
                            const SizedBox(width: 6),
                            IconeMorfico(
                              icone: selecionado
                                  ? Icons.check_circle_rounded
                                  : Icons.circle_outlined,
                              tamanho: 24,
                              cor: selecionado
                                  ? previa.destaque
                                  : previa.textoSecundario,
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _CartaoDeExemplo extends StatelessWidget {
  static const BorderRadius _raio = BorderRadius.all(Radius.circular(14));

  final CoresSeniCare cores;

  const _CartaoDeExemplo({required this.cores});

  Widget _linha(double fracao, Color cor) => FractionallySizedBox(
    widthFactor: fracao,
    alignment: Alignment.centerLeft,
    child: Container(
      height: 6,
      decoration: BoxDecoration(
        color: cor,
        borderRadius: BorderRadius.circular(3),
      ),
    ),
  );

  @override
  Widget build(BuildContext context) {
    return CustomPaint(
      foregroundPainter: PintorAresta(
        raio: _raio,
        borda: cores.borda,
        brilho: cores.brilhoDaBorda,
      ),
      child: Container(
        padding: const EdgeInsets.all(10),
        decoration: BoxDecoration(
          borderRadius: _raio,
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: cores.vidro,
          ),
        ),
        child: Row(
          children: [
            Container(
              width: 28,
              height: 28,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: cores.destaque,
              ),
              child: Icon(
                Icons.notifications_active_rounded,
                size: 16,
                color: cores.sobreDestaque,
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  _linha(0.9, cores.texto),
                  const SizedBox(height: 6),
                  _linha(0.6, cores.textoSecundario),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
