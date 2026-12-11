module.exports = {
  preset: '@react-native/jest-preset',
  moduleFileExtensions: ['ts', 'tsx', 'js', 'jsx', 'json', 'node'],
  // Allow ESM packages (e.g. @react-navigation) to be transformed by Babel
  transformIgnorePatterns: [
    'node_modules/(?!(react-native|@react-native|@react-navigation/.*))',
  ],
  // Mock TurboModuleRegistry before any test modules are loaded
  setupFiles: ['./jest.setup.js'],
  moduleNameMapper: {
    // react-native itself is resolved from the workspace root by
    // @react-native/jest-preset, so no react-native mapping is needed here.
    // Resolve workspace packages to their source so Jest can find them without a build step
    'react-native-klarna-inapp-sdk':
      '<rootDir>/../packages/klarna-inapp-sdk/src/index',
    '@klarna/react-native-klarna-(.*)':
      '<rootDir>/../packages/klarna-$1/src/index',
  },
};
