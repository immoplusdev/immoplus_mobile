import 'dart:async';

import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_easyloading/flutter_easyloading.dart';
import 'package:gap/gap.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:immoplus/app/core/network/utils/constants.dart';
import 'package:immoplus/app/data/models/auth/customer_registration_body.dart';
import 'package:immoplus/app/data/models/auth/phone_challenge_models.dart';
import 'package:immoplus/app/data/models/remote/files/file_data_model.dart';
import 'package:immoplus/app/features/account/widgets/general_condition_page.dart';
import 'package:immoplus/app/features/referral/data/referral_models.dart';
import 'package:immoplus/app/features/referral/data/referral_repository.dart';
import 'package:immoplus/app/features/registration/widgets/cgu_checkbox.dart';
import 'package:immoplus/app/logic/authentification/registration_cubit.dart';
import 'package:immoplus/app/logic/authentification/registration_cubit_state.dart';
import 'package:immoplus/app/modules/files_uploader.dart/file_uploader_controller.dart';
import 'package:immoplus/app/design_system/design_system.dart';
import 'package:immoplus/app/utils/formuar_controller.dart';
import 'package:immoplus/app/utils/formular_utils.dart';
import 'package:immoplus/app/utils/phone_number_handler.dart';
import 'package:immoplus/app/widgets/custom_loading_button.dart';
import 'package:immoplus/app/widgets/custom_popup.dart';
import 'package:immoplus/app/widgets/custom_text_field.dart';

class DataRouterRegistration {
  String? email;
  String token;
  final String? firstName;
  final String? lastName;
  final String? phoneNumber;
  final String? provider;
  final String? challengeId;
  final String? otp;

  DataRouterRegistration({
    required this.email,
    required this.token,
    this.firstName,
    this.lastName,
    this.phoneNumber,
    this.provider,
    this.challengeId,
    this.otp,
  });
}

class CustomerRegistration extends StatefulWidget {
  const CustomerRegistration({super.key, required this.data});
  final DataRouterRegistration data;

  static String name = "customer_Registration";
  static String routePath() => '/registration';

  @override
  State<CustomerRegistration> createState() => _CustomerRegistrationState();
}

class _CustomerRegistrationState extends State<CustomerRegistration> {
  late FormController _formController;

  final FileUploaderController fileUploaderControllerPhotoIdentite =
      FileUploaderController();
  final FileUploaderController fileUploaderControllerPieceIdentite =
      FileUploaderController();

  final FocusNode _focusNode = FocusNode();
  // final ValueNotifier<bool> _passwordNotifier = ValueNotifier<bool>(false);
  // final ValueNotifier<bool> _passwordConfirmNotifier =
  //     ValueNotifier<bool>(false);
  final ValueNotifier<bool> _cguNotifier = ValueNotifier<bool>(false);

  DateTime? _birthDate;
  String? _nomError;
  String? _prenomError;
  String? _birthDateError;

  final TextEditingController _referralCodeController = TextEditingController();
  final ReferralRepository _referralRepository = ReferralRepository();
  Timer? _referralDebounce;
  bool _isValidatingReferral = false;
  ReferralValidationResult? _referralValidation;
  int _referralRequestId = 0;

  static const _fieldBorderColor = Color(0x1C000000);
  static const _referralValidColor = Color(0xFF16A34A);
  static const _referralValidBg = Color(0xFFECFDF5);
  static const _referralInvalidColor = Color(0xFFDC2626);
  static const _referralInvalidBg = Color(0xFFFEF2F2);
  static const int _referralSampleAmount = 100000;

  @override
  void initState() {
    _focusNode.unfocus();

    _formController = FormController(
        productId: 0,
        firstName: TextEditingController(text: widget.data.firstName ?? ''),
        lastName: TextEditingController(text: widget.data.lastName ?? ''),
        phoneNumber: TextEditingController(text: widget.data.phoneNumber ?? ''),
        email: TextEditingController(text: widget.data.email ?? ''),
        password: TextEditingController(text: ''));

    super.initState();
  }

  @override
  void dispose() {
    _referralDebounce?.cancel();
    _referralCodeController.dispose();
    _focusNode.dispose();
    _cguNotifier.dispose();
    super.dispose();
  }

  void _onReferralCodeChanged(String raw) {
    _referralDebounce?.cancel();
    final trimmed = raw.trim();
    if (trimmed.isEmpty) {
      _referralRequestId++;
      setState(() {
        _isValidatingReferral = false;
        _referralValidation = null;
      });
      return;
    }

    if (trimmed.length < 3) {
      setState(() {
        _isValidatingReferral = false;
        _referralValidation = null;
      });
      return;
    }

    setState(() => _isValidatingReferral = true);
    _referralDebounce = Timer(const Duration(milliseconds: 500), () {
      _validateReferralCode(trimmed);
    });
  }

  Future<void> _validateReferralCode(String code) async {
    final requestId = ++_referralRequestId;
    try {
      final result = await _referralRepository.validateCode(
        code: code,
        reservationAmount: _referralSampleAmount,
      );
      if (!mounted || requestId != _referralRequestId) return;
      setState(() {
        _isValidatingReferral = false;
        _referralValidation = result;
      });
    } catch (_) {
      if (!mounted || requestId != _referralRequestId) return;
      setState(() {
        _isValidatingReferral = false;
        _referralValidation = ReferralValidationResult.invalid(
          code: code,
          reason: 'VALIDATION_ERROR',
        );
      });
    }
  }

  void _clearReferralCode() {
    _referralDebounce?.cancel();
    _referralRequestId++;
    _referralCodeController.clear();
    setState(() {
      _isValidatingReferral = false;
      _referralValidation = null;
    });
  }

  bool get _hasInvalidReferral =>
      _referralCodeController.text.trim().isNotEmpty &&
      !_isValidatingReferral &&
      _referralValidation != null &&
      !_referralValidation!.valid;

  String? get _validatedReferralCode {
    if (_referralValidation?.valid != true) return null;
    final code = _referralValidation?.code?.trim();
    if (code != null && code.isNotEmpty) return code;
    final typed = _referralCodeController.text.trim().toUpperCase();
    return typed.isEmpty ? null : typed;
  }

  Widget _buildReferralField() {
    final isValid = _referralValidation?.valid == true;
    final isInvalid = _hasInvalidReferral;

    final Color borderColor = isValid
        ? _referralValidColor
        : isInvalid
            ? _referralInvalidColor
            : _fieldBorderColor;
    final Color fillColor = isValid
        ? _referralValidBg
        : isInvalid
            ? _referralInvalidBg
            : AppColors.transparent;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Code de parrainage (facultatif)',
          style: AppTypography.font(
            fontSize: 13,
            fontWeight: FontWeight.w500,
            color: AppColors.immoTextSecondary,
          ),
        ),
        const Gap(8),
        TextField(
          controller: _referralCodeController,
          textCapitalization: TextCapitalization.characters,
          onChanged: _onReferralCodeChanged,
          style: AppTypography.font(
            fontSize: 15,
            fontWeight: FontWeight.w500,
            color: AppColors.black,
          ),
          decoration: InputDecoration(
            hintText: 'AMINA-7K2Q',
            hintStyle: AppTypography.font(
              fontSize: 15,
              color: const Color(0xFFB5B9C4),
            ),
            filled: true,
            fillColor: fillColor,
            contentPadding:
                const EdgeInsets.symmetric(horizontal: 20, vertical: 18),
            enabledBorder: _fieldBorder(
              color: borderColor,
              width: (isValid || isInvalid) ? 1.5 : 1,
            ),
            focusedBorder: _fieldBorder(
              color: isValid
                  ? _referralValidColor
                  : isInvalid
                      ? _referralInvalidColor
                      : AppColors.immoBrandAccent,
              width: 1.5,
            ),
            suffixIcon: _isValidatingReferral
                ? const Padding(
                    padding: EdgeInsets.all(16),
                    child: SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: Color(0xFF213EEB),
                      ),
                    ),
                  )
                : isValid
                    ? Padding(
                        padding: const EdgeInsets.only(right: 16),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Icon(
                              Icons.check_rounded,
                              size: 16,
                              color: _referralValidColor,
                            ),
                            const SizedBox(width: 4),
                            Text(
                              'Valide',
                              style: AppTypography.font(
                                fontSize: 13,
                                fontWeight: FontWeight.w600,
                                color: _referralValidColor,
                              ),
                            ),
                          ],
                        ),
                      )
                    : isInvalid
                        ? IconButton(
                            onPressed: _clearReferralCode,
                            icon: const Icon(
                              Icons.cancel_outlined,
                              color: _referralInvalidColor,
                              size: 20,
                            ),
                          )
                        : null,
          ),
        ),
        if (isValid) ...[
          const Gap(8),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Padding(
                padding: EdgeInsets.only(top: 1),
                child: Icon(
                  Icons.check_rounded,
                  size: 15,
                  color: _referralValidColor,
                ),
              ),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  'Code reconnu : ${_referralValidation!.discountRatePercent > 0 ? _referralValidation!.discountRatePercent : 15} % de réduction sur votre première réservation.',
                  style: AppTypography.font(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w500,
                    color: _referralValidColor,
                  ),
                ),
              ),
            ],
          ),
        ] else if (isInvalid) ...[
          const Gap(8),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Padding(
                padding: EdgeInsets.only(top: 1),
                child: Icon(
                  Icons.cancel_outlined,
                  size: 15,
                  color: _referralInvalidColor,
                ),
              ),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  'Ce code est invalide ou désactivé. Aucune réduction ne sera appliquée. Vous pouvez le modifier.',
                  style: AppTypography.font(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w500,
                    color: _referralInvalidColor,
                  ),
                ),
              ),
            ],
          ),
        ],
      ],
    );
  }

  Future<void> _submitRegistration({bool ignoreReferralCode = false}) async {
    if (ignoreReferralCode) {
      _clearReferralCode();
    }

    if (!_validateFields()) return;

    if (!_cguNotifier.value) {
      CustomPopup.toast(
        text: "Les Conditions d'utilisation ne sont pas approuvées",
        toastPosition: EasyLoadingToastPosition.bottom,
      );
      return;
    }

    String? fileId;
    try {
      if (fileUploaderControllerPhotoIdentite.file != null) {
        CustomPopup.showLoagingToast(text: "Envoi de l'image...");
        FileDataModel fileDataModel =
            await fileUploaderControllerPhotoIdentite.upladFile();
        fileId = fileDataModel.data!.id;
        EasyLoading.dismiss();
      }
    } catch (e) {
      EasyLoading.dismiss();
    }

    final formattedBirthDate = DateFormat('yyyy-MM-dd').format(_birthDate!);
    final referralCode = ignoreReferralCode ? null : _validatedReferralCode;

    if (widget.data.challengeId != null && widget.data.otp != null) {
      if (!mounted) return;
      context.read<RgistrationCubitCubit>().completePhoneChallengeRegistration(
            challengeId: widget.data.challengeId!,
            otp: widget.data.otp!,
            profile: PhoneChallengeProfileDto(
              firstName: _formController.firstName!.text.trim(),
              lastName: _formController.lastName!.text.trim(),
              birthDate: formattedBirthDate,
              proKind: null,
              referralCode: referralCode,
            ),
          );
      return;
    }

    final email = _formController.email!.text.trim();
    final password = _formController.password!.text.trim();

    final body = CustomerRegistrationBody(
      avatar: fileId,
      firstName: _formController.firstName!.text,
      lastName: _formController.lastName!.text,
      email: email.isEmpty ? null : email,
      token: widget.data.token,
      phoneNumber: PhoneNumberHandler.formatPhoneNumber(
          _formController.phoneNumber!.text.replaceAll(" ", "")),
      password: password.isEmpty ? null : password,
      provider: widget.data.provider,
      birthDate: formattedBirthDate,
      referralCode: referralCode,
    );

    if (!mounted) return;
    context.read<RgistrationCubitCubit>().createCustomerAccount(
          customerRegistrationBody: body,
        );
  }

  InputBorder _fieldBorder({Color? color, double width = 1, double? radius}) =>
      OutlineInputBorder(
        borderRadius: BorderRadius.circular(radius ?? radiusButton),
        borderSide: BorderSide(color: color ?? _fieldBorderColor, width: width),
      );

  bool get _hasFieldError =>
      _nomError != null || _prenomError != null || _birthDateError != null;

  bool _validateFields() {
    setState(() {
      _nomError =
          FormUtils.fieldValidator(value: _formController.firstName!.text);
      _prenomError =
          FormUtils.fieldValidator(value: _formController.lastName!.text);
      _birthDateError = _birthDate == null
          ? 'Veuillez renseigner votre date de naissance'
          : null;
    });
    return !_hasFieldError;
  }

  Future<void> _pickBirthDate() async {
    final now = DateTime.now();
    DateTime tempDate = _birthDate ?? DateTime(1995, 6, 12);
    if (tempDate.isAfter(now)) {
      tempDate = now;
    }
    await showCupertinoModalPopup<void>(
      context: context,
      builder: (ctx) {
        return Container(
          height: 260,
          color: AppColors.white,
          child: Column(
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  CupertinoButton(
                    onPressed: () {
                      setState(() {
                        _birthDate = tempDate;
                        _birthDateError = null;
                      });
                      Navigator.of(ctx).pop();
                    },
                    child: Text('OK'),
                  ),
                ],
              ),
              Expanded(
                child: CupertinoDatePicker(
                  mode: CupertinoDatePickerMode.date,
                  initialDateTime: tempDate,
                  minimumYear: 1930,
                  maximumDate: now,
                  onDateTimeChanged: (value) {
                    tempDate = value;
                  },
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildBirthDateField() {
    final hasValue = _birthDate != null;
    return GestureDetector(
      onTap: _pickBirthDate,
      child: Container(
        height: 60,
        padding: const EdgeInsets.symmetric(horizontal: 20),
        decoration: BoxDecoration(
          color: AppColors.transparent,
          borderRadius: BorderRadius.circular(radiusButton),
          border: Border.all(
            color: _birthDateError != null ? AppColors.red : _fieldBorderColor,
            width: _birthDateError != null ? 1.3 : 1,
          ),
        ),
        child: Row(
          children: [
            Icon(CupertinoIcons.calendar,
                color: AppColors.immoTextSecondary, size: 20),
            const Gap(12),
            Text(
              hasValue
                  ? DateFormat('dd/MM/yyyy').format(_birthDate!)
                  : 'Date de naissance',
              style: AppTypography.font(
                fontSize: 15,
                color: hasValue ? AppColors.black : AppColors.immoTextSecondary,
              ),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.white,
      appBar: AppBar(
        backgroundColor: AppColors.white,
        elevation: 0,
        leadingWidth: 64,
        leading: Padding(
          padding: const EdgeInsets.only(left: 24),
          child: GestureDetector(
            onTap: () => context.pop(),
            child: Container(
              width: 40,
              height: 40,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: AppColors.primary,
              ),
              child: Icon(
                Icons.arrow_back_ios_rounded,
                color: AppColors.white,
                size: 16,
              ),
            ),
          ),
        ),
      ),
      body: SafeArea(
        child: Column(
          children: [
            Expanded(
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(
                    appPadding, appPadding, appPadding, 0),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    const Gap(8),
                    Text(
                      "Créez votre compte",
                      style:
                          Theme.of(context).textTheme.displayMedium?.copyWith(
                                fontSize: 20,
                                fontWeight: FontWeight.w900,
                                color: const Color(0xFF1F1F1F),
                              ),
                    ),
                    const Gap(16),
                    Text(
                      "Renseignez vos informations pour finaliser votre inscription",
                      style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                            fontSize: 14,
                            fontWeight: FontWeight.w500,
                            color: const Color(0xFFA3A3A3),
                          ),
                    ),
                    const Gap(30),

                    // --- Champs désactivés temporairement ---
                    // InternationalPhoneInput(
                    //   backgroundColor: AppColors.primaryLite,
                    //   initialPhoneNumber: !isPhoneNumberEmpty
                    //       ? (widget.data.phoneNumber!.startsWith('+')
                    //           ? widget.data.phoneNumber
                    //           : '+${widget.data.phoneNumber}')
                    //       : null,
                    //   isEnabled: isPhoneNumberEmpty,
                    //   onValidPhoneNumber: (value) {
                    //     if (value != _formController.phoneNumber!.text) {
                    //       _formController.phoneNumber!.text = value;
                    //     }
                    //   },
                    //   onInputValidated: (p0) {},
                    //   validator: (String? value) =>
                    //       FormUtils.numberValidator(number: value),
                    // ),
                    // Gap(10),
                    // CustomTextField(
                    //   isEnabled: isEmailEmpty,
                    //   controller: _formController.email,
                    //   prefixIcon: Icon(CupertinoIcons.mail),
                    //   labelText: 'Email',
                    //   textInputType: TextInputType.emailAddress,
                    //   validator: (String? value) =>
                    //       FormUtils.emailValidator(email: value),
                    // ),

                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(
                          child: CustomTextField(
                            controller: _formController.firstName,
                            labelText: "Nom",
                            autofocus: true,
                            fontSize: 15,
                            fillColor: AppColors.transparent,
                            contentPadding: const EdgeInsets.symmetric(
                                horizontal: 20, vertical: 18),
                            enabledBorder: _fieldBorder(
                                color: _nomError != null ? AppColors.red : null,
                                width: _nomError != null ? 1.3 : 1,
                                radius: 16),
                            focusedBorder: _fieldBorder(
                                color: _nomError != null
                                    ? AppColors.red
                                    : AppColors.immoBrandAccent,
                                width: 1.5,
                                radius: 16),
                            onChanged: (_) {
                              if (_nomError != null) {
                                setState(() => _nomError = null);
                              }
                            },
                          ),
                        ),
                        const Gap(12),
                        Expanded(
                          child: CustomTextField(
                            controller: _formController.lastName,
                            labelText: "Prénom",
                            fontSize: 15,
                            fillColor: AppColors.transparent,
                            contentPadding: const EdgeInsets.symmetric(
                                horizontal: 20, vertical: 18),
                            enabledBorder: _fieldBorder(
                                color:
                                    _prenomError != null ? AppColors.red : null,
                                width: _prenomError != null ? 1.3 : 1,
                                radius: 16),
                            focusedBorder: _fieldBorder(
                                color: _prenomError != null
                                    ? AppColors.red
                                    : AppColors.immoBrandAccent,
                                width: 1.5,
                                radius: 16),
                            onChanged: (_) {
                              if (_prenomError != null) {
                                setState(() => _prenomError = null);
                              }
                            },
                          ),
                        ),
                      ],
                    ),
                    const Gap(10),
                    _buildBirthDateField(),
                    const Gap(14),
                    _buildReferralField(),
                    if (_hasFieldError) ...[
                      const Gap(8),
                      Padding(
                        padding: const EdgeInsets.only(left: 4),
                        child: Text(
                          _nomError ?? _prenomError ?? _birthDateError ?? '',
                          style: AppTypography.font(
                              color: AppColors.red, fontSize: 12),
                        ),
                      ),
                    ],

                    // ValueListenableBuilder<bool>(
                    //   valueListenable: _passwordNotifier,
                    //   builder: (BuildContext context, bool value, child) {
                    //     return CustomTextField(
                    //       prefixIcon: Icon(CupertinoIcons.lock),
                    //       textInputType: TextInputType.visiblePassword,
                    //       textInputAction: TextInputAction.next,
                    //       controller: _formController.password,
                    //       obscureText: !value,
                    //       sufixIcon: IconButton(
                    //         onPressed: () {
                    //           _passwordNotifier.value = !value;
                    //         },
                    //         icon: Icon(
                    //           value
                    //               ? Icons.visibility_off_rounded
                    //               : Icons.visibility_rounded,
                    //         ),
                    //       ),
                    //       labelText: 'Mot de passe',
                    //       onFieldSubmitted: (_) {
                    //         FocusScope.of(context).nextFocus();
                    //       },
                    //       validator: (String? value) =>
                    //           FormUtils.passwordValidator(password: value),
                    //     );
                    //   },
                    // ),
                    // ValueListenableBuilder<bool>(
                    //   valueListenable: _passwordConfirmNotifier,
                    //   builder: (BuildContext context, bool value, child) {
                    //     return CustomTextField(
                    //       textInputAction: TextInputAction.done,
                    //       textInputType: TextInputType.visiblePassword,
                    //       prefixIcon: Icon(CupertinoIcons.lock),
                    //       controller: _formController.passwordConfirm,
                    //       obscureText: !value,
                    //       sufixIcon: IconButton(
                    //         onPressed: () {
                    //           _passwordConfirmNotifier.value = !value;
                    //         },
                    //         icon: Icon(
                    //           value
                    //               ? Icons.visibility_off_rounded
                    //               : Icons.visibility_rounded,
                    //         ),
                    //       ),
                    //       labelText: 'Confirmation du mot de passe',
                    //       onFieldSubmitted: (_) {
                    //         FocusScope.of(context).unfocus();
                    //       },
                    //       validator: (String? value) {
                    //         if (value == null || value.isEmpty) {
                    //           return 'Veuillez entrer un mot de passe';
                    //         } else if (value != _formController.password!.text) {
                    //           return 'Le mot de passe ne correspond pas';
                    //         }
                    //         return null;
                    //       },
                    //     );
                    //   },
                    // ),
                    const Gap(20),
                  ],
                ),
              ),
            ),
            Padding(
              padding:
                  const EdgeInsets.fromLTRB(appPadding, 12, appPadding, 20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  CguCheckbox(
                    cguNotifier: _cguNotifier,
                    onTermsTap: () {
                      showModalBottomSheet(
                        shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(20)),
                        isScrollControlled: true,
                        useRootNavigator: true,
                        showDragHandle: true,
                        context: context,
                        builder: (context) => const FractionallySizedBox(
                            heightFactor: 0.9, child: GeneralConditionPage()),
                      );
                    },
                  ),
                  const Gap(16),
                  BlocBuilder<RgistrationCubitCubit, RegistrationCubitState>(
                    builder: (context, state) {
                      final isLoading = state is REGISTRATION_LOADING;
                      return Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          CustomLoadingButtom(
                            isLoading: isLoading,
                            onClick: isLoading
                                ? null
                                : () => _submitRegistration(),
                            text: "créer mon compte",
                          ),
                          if (_hasInvalidReferral) ...[
                            const Gap(8),
                            TextButton(
                              onPressed: isLoading
                                  ? null
                                  : () => _submitRegistration(
                                      ignoreReferralCode: true),
                              child: Text(
                                'Continuer sans code',
                                style: AppTypography.font(
                                  fontSize: 14.5,
                                  fontWeight: FontWeight.w600,
                                  color: AppColors.primary,
                                ),
                              ),
                            ),
                          ],
                        ],
                      );
                    },
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// class AlwaysDisabledFocusNode extends FocusNode {
//   @override
//   bool get hasFocus => false;
// }
