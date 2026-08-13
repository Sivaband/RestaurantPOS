enum LoginType {
  password,
  otp
}

class SignInModel {
  String mobileNumber;
  String password;
  LoginType loginType;

  SignInModel({
    this.mobileNumber = '',
    this.password = '',
    this.loginType = LoginType.password,
  });
}