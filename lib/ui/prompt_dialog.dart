import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import 'estilo.dart';

/// Copia el texto para generar la imagen y lo muestra.
Future<void> mostrarPrompt(BuildContext context, String texto) => showDialog<void>(context: context, builder: (_) => _PromptDialog(texto));

class _PromptDialog extends StatefulWidget {
  final String texto;
  const _PromptDialog(this.texto);
  @override
  State<_PromptDialog> createState() => _PromptDialogState();
}

class _PromptDialogState extends State<_PromptDialog> {
  bool? _copiado;

  @override
  void initState() {
    super.initState();
    _copiar();
  }

  Future<void> _copiar() async {
    var bien = true;
    try {
      await Clipboard.setData(ClipboardData(text: widget.texto));
    } catch (_) {
      bien = false;
    }
    if (mounted) setState(() => _copiado = bien);
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: const Text('Prompt para imagen'),
    content: SizedBox(
      width: 620,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (_copiado != null)
            _copiado!
                ? const NotaListo('Ya está copiado. Pégalo en ChatGPT, Gemini u otro generador de imágenes.')
                : const Text('No se pudo copiar solo. Selecciona el texto y cópialo.', style: TextStyle(color: cRojo)),
          Flexible(
            child: Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: const Color(0xFFFAFAF7),
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: cBorde),
              ),
              child: SingleChildScrollView(child: SelectableText(widget.texto, style: const TextStyle(fontSize: 13, height: 1.4))),
            ),
          ),
        ],
      ),
    ),
    actions: [
      TextButton.icon(onPressed: _copiar, icon: const Icon(Icons.copy, size: 18), label: const Text('Copiar')),
      TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cerrar')),
    ],
  );
}
