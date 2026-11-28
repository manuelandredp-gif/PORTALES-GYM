import 'package:flutter/material.dart';

/// Campo de texto estándar de la app (el estilo visual lo da el tema).
///
/// Para contraseñas, usar [CampoTexto.password], que agrega el botón de
/// mostrar/ocultar.
class CampoTexto extends StatefulWidget {
  const CampoTexto({
    super.key,
    required this.etiqueta,
    this.controller,
    this.hint,
    this.keyboardType,
    this.textInputAction,
    this.validator,
    this.onChanged,
    this.onSubmitted,
    this.enabled = true,
    this.autofillHints,
    this.esPassword = false,
    this.iconoInicio,
  });

  /// Atajo para campos de contraseña (obscureText + botón de ojo).
  const CampoTexto.password({
    Key? key,
    required String etiqueta,
    TextEditingController? controller,
    String? hint,
    TextInputAction? textInputAction,
    String? Function(String?)? validator,
    void Function(String)? onChanged,
    void Function(String)? onSubmitted,
    bool enabled = true,
    Iterable<String>? autofillHints,
  }) : this(
         key: key,
         etiqueta: etiqueta,
         controller: controller,
         hint: hint,
         keyboardType: TextInputType.visiblePassword,
         textInputAction: textInputAction,
         validator: validator,
         onChanged: onChanged,
         onSubmitted: onSubmitted,
         enabled: enabled,
         autofillHints: autofillHints,
         esPassword: true,
         iconoInicio: Icons.lock_outline,
       );

  final String etiqueta;
  final TextEditingController? controller;
  final String? hint;
  final TextInputType? keyboardType;
  final TextInputAction? textInputAction;
  final String? Function(String?)? validator;
  final void Function(String)? onChanged;
  final void Function(String)? onSubmitted;
  final bool enabled;
  final Iterable<String>? autofillHints;
  final bool esPassword;
  final IconData? iconoInicio;

  @override
  State<CampoTexto> createState() => _CampoTextoState();
}

class _CampoTextoState extends State<CampoTexto> {
  late bool _oculto = widget.esPassword;

  @override
  Widget build(BuildContext context) {
    return TextFormField(
      controller: widget.controller,
      enabled: widget.enabled,
      obscureText: _oculto,
      keyboardType: widget.keyboardType,
      textInputAction: widget.textInputAction,
      autofillHints: widget.autofillHints,
      validator: widget.validator,
      onChanged: widget.onChanged,
      onFieldSubmitted: widget.onSubmitted,
      autovalidateMode: AutovalidateMode.onUserInteraction,
      decoration: InputDecoration(
        labelText: widget.etiqueta,
        hintText: widget.hint,
        prefixIcon: widget.iconoInicio == null
            ? null
            : Icon(widget.iconoInicio),
        suffixIcon: widget.esPassword
            ? IconButton(
                onPressed: () => setState(() => _oculto = !_oculto),
                icon: Icon(
                  _oculto
                      ? Icons.visibility_outlined
                      : Icons.visibility_off_outlined,
                ),
                tooltip: _oculto ? 'Mostrar contraseña' : 'Ocultar contraseña',
              )
            : null,
      ),
    );
  }
}
