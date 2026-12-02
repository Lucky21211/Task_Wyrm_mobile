import 'package:flutter/material.dart';
import '../core/api/auth_api.dart';
import 'design.dart';
import 'security.dart';

class CloudAccount extends StatefulWidget {
  final VoidCallback onSignedIn;
  const CloudAccount({super.key, required this.onSignedIn});
  @override
  State<CloudAccount> createState() => _CloudAccountState();
}

class _CloudAccountState extends State<CloudAccount> {
  final name = TextEditingController(),
      email = TextEditingController(),
      password = TextEditingController(),
      repeat = TextEditingController();
  bool registration = false, busy = false, visible = false;
  String? error;
  @override
  void dispose() {
    name.dispose();
    email.dispose();
    password.dispose();
    repeat.dispose();
    super.dispose();
  }

  Future<void> submit() async {
    if (busy) return;
    if (email.text.trim().isEmpty ||
        password.text.isEmpty ||
        (registration && name.text.trim().isEmpty)) {
      setState(() => error = 'Заполните поля формы');
      return;
    }
    setState(() {
      busy = true;
      error = null;
    });
    try {
      if (registration)
        await AuthApi.register(
            name: name.text.trim(),
            email: email.text.trim(),
            password: password.text);
      await AuthApi.login(email: email.text.trim(), password: password.text);
      if (mounted) widget.onSignedIn();
    } catch (e) {
      if (mounted)
        setState(() => error = e.toString().replaceFirst('Exception: ', ''));
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  void switchMode() {
    setState(() {
      registration = !registration;
      repeat.clear();
      error = null;
    });
  }

  Widget field(TextEditingController controller, String label, IconData icon,
      {bool secret = false}) {
    return Padding(
        padding: const EdgeInsets.only(bottom: 14),
        child: TextField(
            controller: controller,
            obscureText: secret && !visible,
            style: const TextStyle(color: Colors.white, fontSize: 17),
            keyboardType: controller == email
                ? TextInputType.emailAddress
                : TextInputType.text,
            autofillHints: [
              if (controller == email)
                AutofillHints.email
              else if (secret)
                registration
                    ? AutofillHints.newPassword
                    : AutofillHints.password
              else
                AutofillHints.name
            ],
            onSubmitted: controller == (registration ? repeat : password)
                ? (_) => submit()
                : null,
            decoration: InputDecoration(
                labelText: label,
                prefixIcon: Icon(icon, color: Colors.white),
                suffixIcon: secret
                    ? IconButton(
                        tooltip: 'Показать пароль',
                        onPressed: () => setState(() => visible = !visible),
                        icon: Icon(visible
                            ? Icons.visibility_off_outlined
                            : Icons.visibility_outlined))
                    : null,
                fillColor: const Color(0x8a354d71),
                enabledBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(28),
                    borderSide: const BorderSide(color: Color(0xff7794ae))))));
  }

  @override
  Widget build(BuildContext context) {
    final width = MediaQuery.sizeOf(context).width.clamp(0.0, 480.0);
    final title = Text(registration ? 'Регистрация' : 'С возвращением',
        textAlign: TextAlign.center,
        style: TextStyle(
            color: Colors.white,
            fontWeight: FontWeight.w800,
            fontSize: width < 360 ? 28 : 34,
            letterSpacing: -1));
    final subtitle = Text(
        registration
            ? 'Создайте аккаунт в Task Wyrm'
            : 'Войдите в свой аккаунт Task Wyrm',
        textAlign: TextAlign.center,
        style: const TextStyle(fontSize: 16, color: Color(0xffd3e3fa)));
    final card = Container(
        margin: const EdgeInsets.symmetric(horizontal: 10),
        padding: const EdgeInsets.fromLTRB(18, 26, 18, 22),
        decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(32),
            border: Border.all(color: const Color(0xff9cbcd7)),
            gradient: const LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [
                  Color(0xdf476a92),
                  Color(0xe41b304c),
                  Color(0xdc122742),
                  Color(0xec355f87)
                ],
                stops: [
                  0,
                  .28,
                  .69,
                  1
                ]),
            boxShadow: const [
              BoxShadow(color: Color(0x66539bda), blurRadius: 13)
            ]),
        child: AutofillGroup(
            child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
              if (!registration) ...[
                title,
                const SizedBox(height: 7),
                subtitle,
                const SizedBox(height: 25)
              ],
              if (registration) field(name, 'Имя', Icons.person_outline),
              field(email, 'Email', Icons.mail_outline),
              field(password, 'Пароль', Icons.lock_outline, secret: true),
              if (registration)
                field(repeat, 'Повторить пароль', Icons.lock_outline,
                    secret: true),
              if (error != null)
                Text(error!, style: const TextStyle(color: Color(0xffffc1ab))),
              const SizedBox(height: 10),
              DecoratedBox(
                  decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(30),
                      border: Border.all(color: const Color(0xff71f5ff)),
                      gradient: const LinearGradient(
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                          colors: [
                            Color(0xff1be4ed),
                            Color(0xff0083a0),
                            Color(0xff12c1d4)
                          ])),
                  child: FilledButton(
                      style: FilledButton.styleFrom(
                          backgroundColor: Colors.transparent,
                          foregroundColor: Colors.white),
                      onPressed: busy ? null : submit,
                      child: Text(busy
                          ? 'Подождите…'
                          : registration
                              ? 'Создать аккаунт'
                              : 'Войти'))),
              if (!registration) ...[
                const SizedBox(height: 12),
                TextButton(
                    style: TextButton.styleFrom(
                        backgroundColor: const Color(0x8747638c),
                        foregroundColor: Colors.white,
                        side: const BorderSide(color: Color(0xff8da9c6)),
                        minimumSize: const Size(48, 48)),
                    onPressed: busy ? null : switchMode,
                    child: const Text('Регистрация'))
              ]
            ])));
    return Scaffold(
        body: SafeArea(
            child: Center(
                child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 480),
                    child: LayoutBuilder(
                        builder: (c, box) => SingleChildScrollView(
                            child: ConstrainedBox(
                                constraints:
                                    BoxConstraints(minHeight: box.maxHeight),
                                child: Stack(children: [
                                  Positioned.fill(child:Image.asset(mountain,fit:BoxFit.cover,
                                    alignment:const Alignment(.6,0),excludeFromSemantics:true)),
                                  Positioned.fill(child:DecoratedBox(decoration:BoxDecoration(
                                    gradient:LinearGradient(begin:Alignment.topCenter,end:Alignment.bottomCenter,
                                    colors:[const Color(0x8005152d),const Color(0x40243954),const Color(0x90213750)])))),
                                  Positioned(bottom:0,left:0,right:0,height:width*.48,
                                    child:ShaderMask(blendMode:BlendMode.dstIn,shaderCallback:(r)=>const LinearGradient(
                                      begin:Alignment.topCenter,end:Alignment.bottomCenter,colors:[Colors.transparent,Colors.white,Colors.white],
                                      stops:[0,.28,1]).createShader(r),child:Image.asset('assets/cloud/account-valley.png',fit:BoxFit.cover))),                                  Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.stretch,
                                      children: [
                                        if (!registration)
                                          Image.asset(
                                              'assets/cloud/account-dragon.png',
                                              width: width,
                                              height: width * .69,
                                              fit: BoxFit.cover)
                                        else ...[
                                          Align(
                                              alignment: Alignment.centerLeft,
                                              child: IconButton(
                                                  tooltip: 'Назад',
                                                  onPressed:
                                                      busy ? null : switchMode,
                                                  icon: const Icon(Icons
                                                      .arrow_back_ios_new))),
                                          SizedBox(height: width * .13),
                                          title,
                                          const SizedBox(height: 8),
                                          subtitle,
                                          const SizedBox(height: 30)
                                        ],
                                        card,
                                        if (!registration)
                                          Center(
                                              child: TextButton(
                                                  onPressed: () =>
                                                      resetAccess(context),
                                                  child: const Text(
                                                      'Забыли пароль?'))),
                                        SizedBox(
                                            height:
                                                registration ? width * .34 : 18)
                                      ])
                                ]))))))));
  }
}

