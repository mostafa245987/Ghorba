// Build a separate Flutter test project from this repository's lib-only layout.
import {cpSync, mkdirSync, writeFileSync, existsSync} from 'node:fs'
import {join,resolve} from 'node:path'
import {fileURLToPath} from 'node:url'
const root=fileURLToPath(new URL('../',import.meta.url))
const target=resolve(process.argv[2] || '../ghorba-preview')
mkdirSync(target)
for(const file of ['src','main.dart']) cpSync(join(root,file),join(target,'lib',file),{recursive:true})
cpSync(join(root,'backend/flutter/test'),join(target,'test'),{recursive:true})
cpSync(join(root,'backend/flutter/pubspec.yaml'),join(target,'pubspec.yaml'))
const tabs=join(target,'lib/src/app/tabs/tabs_layout.dart')
if(!existsSync(tabs)) writeFileSync(tabs,`import 'package:flutter/material.dart';
class TabsLayout extends StatelessWidget {
  const TabsLayout({super.key});
  @override
  Widget build(BuildContext context) => const Scaffold(
    body: Center(child: Text('Verified • dashboard omitted in preview')),
  );
}
`)
