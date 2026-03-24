// import 'package:flutter/material.dart';
// import 'package:xvanFieldOpt/Constants.dart';
//
// class CustomtextFiled extends StatefulWidget {
//   final TextEditingController textCardController;
//   final Function()? onEditingComplete;
//   final void Function(String)? onChanged;
//   final void Function()? onClear;
//   final String? labelText;
//   final TextInputType? keyboardType;
//   final FocusNode? focusNode;
//   final String? hintText;
//   final IconData? prefixIconData;
//   final double? borderRaduis;
//   final String textType;
//   final String? password;
//     bool selectAllOnFocus=false;
//   final double fontSize;
//   CustomtextFiled(
//       {super.key,
//         required this.textCardController,
//         this.focusNode,
//         this.labelText,
//         this.hintText,
//         this.keyboardType,
//         this.onEditingComplete,
//         this.prefixIconData,
//         this.borderRaduis,
//         required this.textType,
//         this.password,
//         this.onChanged,
//         this.fontSize = 16,
//         this.onClear,
//         required this.selectAllOnFocus
//
//       });
//
//   @override
//   State<CustomtextFiled> createState() => _CustomtextFiledState();
// }
//
// class _CustomtextFiledState extends State<CustomtextFiled> {
//   bool isDisplayClearButton = false;
//   @override
//   Widget build(BuildContext context) {
//     return TextFormField(
//       onTap: () {
//         if(widget.selectAllOnFocus) {
//           widget.textCardController.selection = TextSelection(
//             baseOffset: 0,
//             extentOffset: widget.textCardController.text.length,
//           );
//         }
//       },
//
//       // textAlign: isRTL(widget.textCardController.text)?TextAlign.right:TextAlign.left,
//       style: TextStyle(fontSize: widget.fontSize),
//       onEditingComplete: widget.onEditingComplete,
//       onChanged: (value) {
//         if (widget.onChanged == null) return;
//         widget.onChanged!(value);
//         // widget.textCardController.text=replaceArabicNumber(value);
//         // setState(() {
//         // });
//       },
//
//       obscureText: widget.textType == "password" ||
//           widget.textType == "confirmPassword"
//           ? true
//           : false,
//       validator: validator,
//       focusNode: widget.focusNode,
//       keyboardType: widget.keyboardType,
//       controller: widget.textCardController,
//       // textAlign: TextAlign.left,
//       cursorColor: Constants.primaryColor1,
//       decoration: InputDecoration(
//           suffixIcon: (widget.textCardController.text.isNotEmpty)
//               ? IconButton(
//               focusColor: Constants.primaryColor1,
//               color: Constants.primaryColor1,
//               onPressed: () {
//                 // if(textCardController.text==null) return;
//                 widget.textCardController.clear();
//                 if (widget.onClear != null) {
//                   widget.onClear!();
//                 }
//               },
//               icon: const Icon(Icons.clear))
//               : null,
//
//
//           // prefixIcon: Icon(
//           //   widget.prefixIconData ?? null,
//           //   color: Constants.primaryColor1,
//           // ),
//           labelText: widget.labelText,
//           //hintText: widget.hintText,
//           errorBorder: OutlineInputBorder(
//             // width: 0.0 produces a thin "hairline" border
//               borderSide: const BorderSide(color: Colors.red, width: 1.0),
//               borderRadius:
//               BorderRadius.circular(widget.borderRaduis ?? 15)),
//           labelStyle: TextStyle(color: Constants.primaryColor1),
//     //tarek commented      //hintStyle:          TextStyle(color: Constants.primaryColor1.withOpacity(0.5)),
//           enabledBorder: OutlineInputBorder(
//             // width: 0.0 produces a thin "hairline" border
//               borderSide:              BorderSide(color: Constants.primaryColor1.withOpacity(0.5), width: 0.0),
//               borderRadius:              BorderRadius.circular(widget.borderRaduis ?? 5)
//           ),
//           focusedErrorBorder: OutlineInputBorder(
//             // width: 0.0 produces a thin "hairline" border
//               borderSide: const BorderSide(color: Colors.red, width: 1.0),
//               borderRadius:              BorderRadius.circular(widget.borderRaduis ?? 15)),
//           focusedBorder: OutlineInputBorder(
//             // width: 0.0 produces a thin "hairline" border
//               borderSide:              BorderSide(color: Constants.primaryColor1,width: 0.0),
//               borderRadius:
//               BorderRadius.circular(widget.borderRaduis ?? 15)),
//           prefixStyle: TextStyle(color: Constants.primaryColor1)),
//     );
//   }
//
//   String? validator(String? text) {
//     RegExp arLetters = RegExp(r'[أ-ي]');
//     RegExp enSmallLetters = RegExp(r'[a-z]');
//     RegExp enCapitalLetters = RegExp(r'[A-z]');
//     RegExp enDigits = RegExp(r'[0-9]');
//     RegExp arDigits = RegExp(r'[٠-٩]');
//
//     if (widget.textType == "id") {
//       print("hhh");
//       int totalDigits = 0;
//       int notValid = 0;
//       if (text == null || text == "") {
//         return "";//"${widget.appLocalizaion.idNumberIsRequired}";
//       }
//       arDigits.allMatches(text).forEach((element) {
//         notValid += 1;
//       });
//       enDigits.allMatches(text).forEach((element) {
//         print(element.start);
//         totalDigits += 1;
//       });
//       if (totalDigits < 10 && notValid == 0) {
//         return "";//"${widget.appLocalizaion.idNumberShouldBe10Digits}";
//       } else if (totalDigits > 10) {
//         return "";//"${widget.appLocalizaion.idNumberShouldNotBeMoreThan10Digits}";
//       } else if (notValid > 0) {
//         return "";//"${widget.appLocalizaion.idNumberShouldBeInEnglish}";
//       }
//     } else if (widget.textType == "idName") {
//       print("lll");
//       int totalDigits = 0;
//       int notValid = 0;
//       int totalText = 0;
//       if (text == null || text == "") return null;
//       arDigits.allMatches(text).forEach((element) {
//         totalDigits += 1;
//       });
//       enDigits.allMatches(text).forEach((element) {
//         print(element.start);
//         totalDigits += 1;
//       });
//       arLetters.allMatches(text).forEach((element) {
//         totalText += 1;
//       });
//       enSmallLetters.allMatches(text).forEach((element) {
//         totalText += 1;
//       });
//       enCapitalLetters.allMatches(text).forEach((element) {
//         totalText += 1;
//       });
//       print("value:$totalDigits");
//       // if(totalDigits<10&&notValid==0&&totalText==0){
//       //   return "${widget.appLocalizaion.idNumberShouldBe10Digits}";
//       // }else
//       if (totalDigits > 10 && notValid == 0 && totalText == 0) {
//         return "";//"${widget.appLocalizaion.idNumberShouldNotBeMoreThan10Digits}";
//       }
//       // else if(notValid>0&&totalText==0){
//       //   //
//       //   return "${widget.appLocalizaion.idNumberShouldBeInEnglish}";
//       // }
//
//     } else if (widget.textType == "username") {
//       if (text!.isEmpty) {
//         return "";//"${widget.appLocalizaion.usernameIsRequired}";
//       } else if (text.length <= 3) {
//         return "";//"${widget.appLocalizaion.usernameShouldBeAtLeast3OrMoreLettersOrNumbers}";
//       }
//     } else if (widget.textType == "password") {
//       if (text!.isEmpty) {
//         return "";//"${widget.appLocalizaion.passwordIsRequired}";
//       } else if (text.length <= 3) {
//         return "";//"${widget.appLocalizaion.passwordShouldBeAtLeast4OrMoreLettersOrNumbers}";
//       }
//     } else if (widget.textType == "fullName") {
//       // var arfullName=text!.contains();
//       // var ullName=text.contains(RegExp(r'[أ-ي]'));
//
//       // print(arfullName);
//       if (text!.isEmpty) {
//         return "";//"${widget.appLocalizaion.fullNameIsRequired}";
//       } else if (text.length < 3) {
//         return "";//"${widget.appLocalizaion.fullNameShouldBeAtLeast3OrMoreLettersOrNumbers}";
//       } else if (text.contains(arDigits) || text.contains(enDigits)) {
//         return "";//"${widget.appLocalizaion.fullNameShouldNotContainDigits}";
//       } else if (text.contains(enCapitalLetters) ||
//           text.contains(enSmallLetters)) {
//         return "";//"${widget.appLocalizaion.fullNameShouldNotContainEnglishLetters}";
//       }
//     } else if (widget.textType == "email") {
//       bool emailValid = RegExp(
//           r"^[a-zA-Z0-9.a-zA-Z0-9.!#$%&'*+-/=?^_`{|}~]+@[a-zA-Z0-9]+\.[a-zA-Z]+")
//           .hasMatch(text ?? "");
//
//       if (text!.isEmpty) {
//         return "";//"${widget.appLocalizaion.emailIsRequired}";
//       } else if (!emailValid) {
//         return "";//"${widget.appLocalizaion.emailValidationText}";
//       }
//     } else if (widget.textType == "phoneNumber") {
//       if (text!.isEmpty) {
//         return "";//"${widget.appLocalizaion.mobileNumberIsRequired}";
//       } else if (text.length != 10) {
//         return "";//"${widget.appLocalizaion.mobileNumberShouldBe10Digits}";
//       } else if (text.length == 10) {
//         // text.allMatches(text)
//         int totalDigits = 0;
//         enDigits.allMatches(text).forEach((element) {
//           //print(element.start);
//           totalDigits += 1;
//         });
//
//         // print("totalDigits :${totalDigits}");
//         // print("start with:${text.startsWith("05",0)}");
//         if (totalDigits != 10) {
//           return "";//"${widget.appLocalizaion.mobileNumberShouldBeOnly10Digits}";
//         } else if (text.startsWith("05", 0) == false) {
//           return "";//"${widget.appLocalizaion.mobileNumberShouldBeStartWith05}";
//         }
//       }
//     } else if (widget.textType == "confirmPassword") {
//       // print("is Identical:${identical(text!.trim(), password)}");
//       if (text!.trim() != widget.password) {
//         // print("confiremd:${text}, pw:${widget.password}");
//         return "";//"${widget.appLocalizaion.passwordAreNotIdentical}";
//       }
//     } else if (widget.textType == "qty") {
//       print("text:$text");
//       print("int.tryParse(text!)==null:${int.tryParse(text!)}");
//       if (int.tryParse(text) == null) {
//         print("$text is not int");
//         return "";//"${widget.appLocalizaion.enterValidQtyIsRequired}";
//       } else {
//         int qty = int.tryParse(text) ?? 0;
//         if (qty == 0) {
//           return "";//"${widget.appLocalizaion.enterQtyMoreThanZero}";
//         }
//       }
//     }
//
//     return null;
//   }
//
//
// }
