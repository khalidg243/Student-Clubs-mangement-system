import 'package:digital_club_mangement/Screens/Welcome/components/background.dart';
import 'package:digital_club_mangement/Screens/login/login_screen.dart';
import 'package:digital_club_mangement/Screens/signup/signup_screen.dart';
import 'package:digital_club_mangement/components/rounded_button.dart';
import 'package:digital_club_mangement/constants.dart';
import 'package:flutter/material.dart';

class Body extends StatelessWidget {
  const Body({super.key});


  @override
  Widget build(BuildContext context) {
    Size size =MediaQuery.of(context).size; // provides total height and width of the screen
    return Background(
      child: SingleChildScrollView(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center ,
          children: <Widget>[
            Text(
              "WELCOME TO EMU CLUBS",
               style: TextStyle(fontWeight: FontWeight.bold, color:kPrimaryColor),),
            SizedBox(height: size.height * 0.05,),
          ClipRRect(
                borderRadius: BorderRadius.vertical(
                  top: Radius.circular(125), // Half of width
                  bottom: Radius.circular(125),
                ),
                child: Image.asset(
                  "lib/assets/icons/welc_icon2.png",
                  width: 300,
                  height: 450,
                  fit: BoxFit.cover,
                ),
              ),
            SizedBox(height: size.height * 0.05,),
            RoundedButton(
              text: "LOGIN",
              press: () {Navigator.push(context, MaterialPageRoute(builder: (context){return LoginScreen();
              },
              ),
              );
              },
            ),
            RoundedButton(
              text: "Signup",
              color: kPrimaryLightColor,
              textColor: kPrimaryColor,
              press: () {Navigator.push(context, MaterialPageRoute(builder: (context){return SignupScreen();
              },
              ),
              );
              },
              ),
                           ],
        
            ),
      ));
  }
}

