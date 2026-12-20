{
  config,
  inputs,
  ...
}:
{
  imports = [
    inputs.agenix.nixosModules.default
  ];

  age = {
    identityPaths = [
      "${config.users.users.${config.my.primaryUser}.home}/.config/agenix/age.agekey"
    ];
    secrets.wifi-psk.file = ../../secrets/wifi-psk.age;
  };
}
