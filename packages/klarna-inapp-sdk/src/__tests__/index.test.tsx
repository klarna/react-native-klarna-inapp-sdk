import ts from 'typescript';

describe('published TypeScript declarations', () => {
  it('emits unexpanded ElementRef types without NativeMethods or HostInstance', () => {
    const nestedConfig = ts.sys.resolvePath(
      'packages/klarna-inapp-sdk/tsconfig.json'
    );
    const configPath = ts.sys.fileExists(nestedConfig)
      ? nestedConfig
      : ts.sys.resolvePath('tsconfig.json');
    const packageRoot = configPath.replace(/[/\\]tsconfig\.json$/, '');
    const configFile = ts.readConfigFile(configPath, ts.sys.readFile);
    expect(configFile.error).toBeUndefined();

    const parsed = ts.parseJsonConfigFileContent(
      configFile.config,
      ts.sys,
      packageRoot,
      {
        declaration: true,
        emitDeclarationOnly: true,
        noEmit: false,
      }
    );

    const emitted = new Map<string, string>();
    const program = ts.createProgram(parsed.fileNames, parsed.options);
    const result = program.emit(
      undefined,
      (fileName, text) => {
        if (fileName.endsWith('.d.ts')) {
          const baseName = fileName.split(/[/\\]/).pop() ?? fileName;
          emitted.set(baseName, text);
        }
      },
      undefined,
      true
    );

    expect(result.diagnostics).toEqual([]);

    for (const [fileName, content] of emitted) {
      expect({
        fileName,
        hasNativeMethods: content.includes('NativeMethods'),
      }).toEqual({ fileName, hasNativeMethods: false });
      expect({
        fileName,
        hasHostInstance: content.includes('HostInstance'),
      }).toEqual({ fileName, hasHostInstance: false });
    }

    expect(emitted.get('KlarnaCheckoutView.d.ts')).toContain(
      'checkoutViewRef: React.RefObject<React.ElementRef<typeof RNKlarnaCheckoutView> | null>;'
    );
    expect(emitted.get('KlarnaExpressCheckoutView.d.ts')).toContain(
      'viewRef: React.RefObject<React.ElementRef<typeof RNKlarnaExpressCheckoutView> | null>;'
    );
    expect(emitted.get('KlarnaPaymentView.d.ts')).toContain(
      'paymentViewRef: React.RefObject<React.ElementRef<typeof RNKlarnaPaymentView> | null>;'
    );
    expect(emitted.get('KlarnaStandaloneWebView.d.ts')).toContain(
      'standaloneWebViewRef: React.RefObject<React.ElementRef<typeof RNKlarnaStandaloneWebView> | null>;'
    );
  });
});
