import 'package:elo_vital/src/controller/emergency_contact_controller.dart';
import 'package:elo_vital/src/models/emergency_contact_model.dart';
import 'package:elo_vital/src/utils/form_validators.dart';
import 'package:elo_vital/src/widgets/app_text_field_widget.dart';
import 'package:elo_vital/src/widgets/error_message_widget.dart';
import 'package:elo_vital/src/widgets/loading_button_widget.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

/// Formulário para adicionar um contato de emergência ou editar um existente.
class EmergencyContactFormScreen extends StatefulWidget {
  const EmergencyContactFormScreen({super.key, this.contact});

  /// Contato que está sendo editado, ou null para criar um novo.
  final EmergencyContactModel? contact;

  @override
  State<EmergencyContactFormScreen> createState() =>
      _EmergencyContactFormScreenState();
}

class _EmergencyContactFormScreenState
    extends State<EmergencyContactFormScreen> {
  final formKey = GlobalKey<FormState>();
  late final TextEditingController nameController;
  late final TextEditingController phoneController;
  late final TextEditingController relationshipController;

  bool get _isEditing => widget.contact != null;

  @override
  void initState() {
    super.initState();
    final contact = widget.contact;
    nameController = TextEditingController(text: contact?.name);
    phoneController = TextEditingController(text: contact?.phone);
    relationshipController = TextEditingController(text: contact?.relationship);

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) context.read<EmergencyContactController>().clearError();
    });
  }

  @override
  void dispose() {
    nameController.dispose();
    phoneController.dispose();
    relationshipController.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (!formKey.currentState!.validate()) return;

    final controller = context.read<EmergencyContactController>();
    final name = nameController.text.trim();
    final phone = phoneController.text.trim();
    final relationship = relationshipController.text.trim();

    final contact = widget.contact;
    final success = contact == null
        ? await controller.add(
            name: name,
            phone: phone,
            relationship: relationship.isEmpty ? null : relationship,
          )
        : await controller.update(
            contact,
            name: name,
            phone: phone,
            relationship: relationship.isEmpty ? null : relationship,
          );
    if (!success || !mounted) return;

    Navigator.pop(context, true);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(_isEditing ? 'Editar contato' : 'Novo contato'),
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: Form(
            key: formKey,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                AppTextFieldWidget(
                  controller: nameController,
                  label: 'Nome',
                  textCapitalization: TextCapitalization.words,
                  textInputAction: TextInputAction.next,
                  validator: FormValidators.contactName,
                  inputFormatters: [LengthLimitingTextInputFormatter(150)],
                ),
                const SizedBox(height: 20),
                AppTextFieldWidget(
                  controller: phoneController,
                  label: 'Telefone com DDD',
                  hint: '(11) 91234-5678',
                  keyboardType: TextInputType.phone,
                  textInputAction: TextInputAction.next,
                  validator: FormValidators.phone,
                  inputFormatters: [
                    FilteringTextInputFormatter.allow(RegExp(r'[\d\s()+-]')),
                    LengthLimitingTextInputFormatter(20),
                  ],
                ),
                const SizedBox(height: 20),
                AppTextFieldWidget(
                  controller: relationshipController,
                  label: 'Quem é essa pessoa? (opcional)',
                  hint: 'Filha, vizinho, médico...',
                  textCapitalization: TextCapitalization.sentences,
                  textInputAction: TextInputAction.done,
                  inputFormatters: [LengthLimitingTextInputFormatter(50)],
                  onFieldSubmitted: (_) => _save(),
                ),
                const SizedBox(height: 24),
                Consumer<EmergencyContactController>(
                  builder: (context, controller, child) {
                    return Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        if (controller.errorMessage != null) ...[
                          ErrorMessageWidget(message: controller.errorMessage!),
                          const SizedBox(height: 16),
                        ],
                        LoadingButtonWidget(
                          label: 'Salvar contato',
                          isLoading: controller.isSaving,
                          onPressed: _save,
                        ),
                      ],
                    );
                  },
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
