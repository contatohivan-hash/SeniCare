import 'package:flutter/material.dart';

import '../../core/morph.dart';
import '../../core/tema.dart';
import '../../core/vidro.dart';

class ItemDaBarra {
  final IconData icone;
  final IconData iconeSelecionado;
  final String rotulo;

  const ItemDaBarra({
    required this.icone,
    required this.iconeSelecionado,
    required this.rotulo,
  });
}

class BarraDeVidro extends StatelessWidget {
  static const double _larguraMaxima = 560;
  static const double _margem = 6;

  final List<ItemDaBarra> itens;
  final int selecionado;
  final ValueChanged<int> aoSelecionar;

  const BarraDeVidro({
    super.key,
    required this.itens,
    required this.selecionado,
    required this.aoSelecionar,
  });

  @override
  Widget build(BuildContext context) {
    final MediaQueryData mq = MediaQuery.of(context);
    final TextScaler escala = mq.textScaler.clamp(maxScaleFactor: 1.4);
    final double altura = 48 + escala.scale(18);
    final Color rodape = context.cores.barraNavegacao;
    return DecoratedBox(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            rodape.withValues(alpha: 0),
            rodape.withValues(alpha: 0.92),
            rodape,
          ],
          stops: const [0, 0.55, 1],
        ),
      ),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(14, 6, 14, 10),
          child: Center(
            heightFactor: 1,
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: _larguraMaxima),
              child: MediaQuery(
                data: mq.copyWith(textScaler: escala),
                child: VidroLiquido(
                  raio: BorderRadius.circular(altura / 2),
                  child: SizedBox(
                    height: altura,
                    child: Padding(
                      padding: const EdgeInsets.all(_margem),
                      child: Stack(
                        fit: StackFit.expand,
                        children: [
                          BolhaLiquida(
                            posicao: selecionado,
                            total: itens.length,
                          ),
                          Row(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              for (int i = 0; i < itens.length; i++)
                                Expanded(
                                  child: _Aba(
                                    item: itens[i],
                                    selecionada: i == selecionado,
                                    onTap: () => aoSelecionar(i),
                                  ),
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
      ),
    );
  }
}

class _Aba extends StatelessWidget {
  final ItemDaBarra item;
  final bool selecionada;
  final VoidCallback onTap;

  const _Aba({
    required this.item,
    required this.selecionada,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final c = context.cores;
    return Semantics(
      button: true,
      selected: selecionada,
      label: item.rotulo,
      excludeSemantics: true,
      onTap: onTap,
      child: InkWell(
        onTap: onTap,
        splashFactory: NoSplash.splashFactory,
        highlightColor: Colors.transparent,
        customBorder: const StadiumBorder(),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            IconeMorfico(
              icone: selecionada ? item.iconeSelecionado : item.icone,
              tamanho: 26,
              cor: selecionada ? c.destaque : c.textoSecundario,
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 6),
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(
                  item.rotulo,
                  maxLines: 1,
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: selecionada ? FontWeight.w700 : FontWeight.w500,
                    color: selecionada ? c.texto : c.textoSecundario,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
