%=============================================================================
% Copyright (c) 2016-present Allan CORNET (Nelson)
%=============================================================================
% This file is part of the ngen module for Nelson.
%=============================================================================
% LICENCE_BLOCK_BEGIN
% SPDX-License-Identifier: LGPL-3.0-or-later
% LICENCE_BLOCK_END
%=============================================================================
% entries = ngen_core_module_include_map()
%   Return a table mapping a public core-module C/C++ header onto the Nelson
%   module that provides it, so ngen can auto-wire the extra include directory
%   and Visual Studio ProjectReference a generated builtin needs when its
%   sources #include a header from a core module OUTSIDE the fixed set the
%   builtin template hard-codes.
%
%   Each entry is a struct with fields:
%     .module     the core module short name (e.g. characters_encoding);
%     .includeDir the MSBuild include directory
%                 ($(SolutionDir)modules/<m>/src/include);
%     .vcxproj    the ProjectReference Include path, relative to a builtin
%                 vcxproj at modules/<name>/builtin/c/;
%     .guid       the module vcxproj ProjectGuid (lower-case, as the template
%                 ProjectReferences spell it);
%     .headers    a cellstr of the public headers the module exposes.
%
%   GENERATED from the Nelson source tree (modules/<m>/src/c/*.vcxproj for the
%   ProjectGuid, modules/<m>/src/include for the public headers). Refresh it by
%   re-running the generator against an updated tree. Keep the list sorted by
%   module so the emitted vcxproj stays deterministic (the golden test depends
%   on it).
function entries = ngen_core_module_include_map()
  entries = struct('module', {}, 'includeDir', {}, 'vcxproj', {}, 'guid', {}, 'headers', {});
  entries(end + 1) = ngen_entry('characters_encoding', 'nlsCharacters_encoding.vcxproj', '{a75dc538-eefa-4873-888b-a034a7ee72c5}', {'characters_encoding.hpp'});
  entries(end + 1) = ngen_entry('string', 'nlsString.vcxproj', '{601eba38-309b-4b7b-919e-e736690a82b5}', {'Blanks.hpp', 'ConvertCharsToStrings.hpp', 'ConvertStringsToChars.hpp', 'HorzCatString.hpp', 'IntegerToString.hpp', 'IsLetter.hpp', 'MatrixToString.hpp', 'NumberToString.hpp', 'RegularExpression.hpp', 'StringCompare.hpp', 'StringContains.hpp', 'StringCount.hpp', 'StringDeblank.hpp', 'StringEndsWith.hpp', 'StringFind.hpp', 'StringIsEqual.hpp', 'StringJoin.hpp', 'StringJustify.hpp', 'StringLength.hpp', 'StringMatches.hpp', 'StringModern.hpp', 'StringPattern.hpp', 'StringPrintf.hpp', 'StringReplace.hpp', 'StringStartsWith.hpp', 'StringToDouble.hpp', 'StringToDoubleComplex.hpp', 'StringTrim.hpp', 'ToChar.hpp', 'ToLower.hpp', 'ToUpper.hpp'});
  entries(end + 1) = ngen_entry('types', 'nlsTypes.vcxproj', '{ab85e897-56b7-4792-8a8e-f3797be2b7cc}', {'ArrayOf.hpp', 'ArrayOfClassDeclarations.hpp', 'ArrayOfConstructorsDeclarations.hpp', 'ArrayOfContentDeclarations.hpp', 'ArrayOfCoreDeclarations.hpp', 'ArrayOfHandleDeclarations.hpp', 'ArrayOfIndexPlan.hpp', 'ArrayOfIndexingDeclarations.hpp', 'ArrayOfMissingDeclarations.hpp', 'ArrayOfPrivateDeclarations.hpp', 'ArrayOfStringDeclarations.hpp', 'ArrayOfStructDeclarations.hpp', 'ArrayOfTableDeclarations.hpp', 'ArrayOfVector.hpp', 'ArrayOfView.hpp', 'ClassName.hpp', 'ClassToString.hpp', 'ClassdefLayout.hpp', 'Data.hpp', 'Decomplexify.hpp', 'Dimensions.hpp', 'FindCommonColonType.hpp', 'FindCommonConcatenateType.hpp', 'FindCommonType.hpp', 'FunctionHandleOwner.hpp', 'GraphicsObjectClassNameResolver.hpp', 'HandleGenericObject.hpp', 'HandleManager.hpp', 'HandleState.hpp', 'InputOutputArgumentsCheckers.hpp', 'IsValidFieldname.hpp', 'IsValidVariableName.hpp', 'MakeValidFieldname.hpp', 'MatrixCheck.hpp', 'MutableArrayOfView.hpp', 'SparseArrayOf.hpp', 'StringToClass.hpp', 'Types.hpp'});
  entries(end + 1) = ngen_entry('interpreter', 'nlsInterpreter.vcxproj', '{17135b09-bc25-448e-9750-c09a87fde6f8}', {'AbstractSyntaxTree.hpp', 'ActionMenu.hpp', 'AnonymousCapturedNames.hpp', 'AnonymousElementwiseAnalyzer.hpp', 'AnonymousMacroFunctionDef.hpp', 'BuiltInFunctionDef.hpp', 'BuiltInFunctionDefManager.hpp', 'Bytecode.hpp', 'BytecodeChunk.hpp', 'BytecodeCompiler.hpp', 'BytecodeVM.hpp', 'BytecodeVMInternal.hpp', 'CallStack.hpp', 'CallbackBase.hpp', 'CallbackQueue.hpp', 'CheckIfWhileCondition.hpp', 'ClassdefConcatenationHelpers.hpp', 'ClassdefConstruct.hpp', 'ClassdefHandleFinalization.hpp', 'ClassdefHandleObject.hpp', 'ClassdefMixinNames.hpp', 'ClassdefParser.hpp', 'ClassdefParserAttributes.hpp', 'ClassdefParserConstants.hpp', 'ClassdefParserDefinitionQuery.hpp', 'ClassdefParserGenerator.hpp', 'ClassdefParserHelpers.hpp', 'ClassdefParserNative.hpp', 'ClassdefParserRegistration.hpp', 'ClassdefParserRegistry.hpp', 'ClassdefParserScanner.hpp', 'ClassdefParserTokenizer.hpp', 'ClassdefParserValidation.hpp', 'ClassdefPropertyAccess.hpp', 'ClassdefSerialization.hpp', 'ClassdefSuperCall.hpp', 'ClassdefWeakReference.hpp', 'ClearHandle.hpp', 'CodeAnalyzer.hpp', 'CodeAnalyzerAst.hpp', 'CodeAnalyzerCache.hpp', 'CodeAnalyzerConfig.hpp', 'CodeAnalyzerDataflow.hpp', 'CodeAnalyzerDataflowClassdef.hpp', 'CodeAnalyzerDataflowFixes.hpp', 'CodeAnalyzerDataflowImports.hpp', 'CodeAnalyzerFunctionModel.hpp', 'CodeAnalyzerLineMarkers.hpp', 'CodeAnalyzerRules.hpp', 'CodeAnalyzerSemanticShadows.hpp', 'CodeAnalyzerSuppressions.hpp', 'CodeAnalyzerSyntaxRules.hpp', 'CodeAnalyzerTextRules.hpp', 'CommandQueue.hpp', 'Comments.hpp', 'ConstantPool.hpp', 'ContainersMapObject.hpp', 'Context.hpp', 'DeleteOnCleanupHandleObject.hpp', 'EvaluateBuiltinCatchRuntimeException.hpp', 'Evaluator.hpp', 'EventCallback.hpp', 'EventQueue.hpp', 'FileFunction.hpp', 'FileParser.hpp', 'FunctionDef.hpp', 'FunctionsInMemory.hpp', 'GatewayHelpers.hpp', 'GenericTable.hpp', 'GraphicCallback.hpp', 'Keywords.hpp', 'LexerContext.hpp', 'LexerInterface.hpp', 'LocalFunctionsTable.hpp', 'MacroFunctionDef.hpp', 'MainThreadTaskQueue.hpp', 'MexFunctionDef.hpp', 'NelsonCodeIndent.hpp', 'NelsonFormattingTokens.hpp', 'NelsonGateway.hpp', 'NelsonReadyNamedMutex.hpp', 'OnCleanupObjectHandle.hpp', 'Operators.hpp', 'ParseFile.hpp', 'ParserInterface.hpp', 'ParserState.hpp', 'PathFunctionIndexer.hpp', 'PathFunctionIndexerManager.hpp', 'PositionScript.hpp', 'ProfilerHelpers.hpp', 'QueueCommon.hpp', 'QueueProcessing.hpp', 'RuntimeDispatch.hpp', 'ScalarBuiltinFastPath.hpp', 'Scope.hpp', 'SlotMap.hpp', 'StackEntry.hpp', 'VMCallFrame.hpp', 'VariablesTable.hpp'});
  entries(end + 1) = ngen_entry('elementary_functions', 'nlsElementary_functions.vcxproj', '{c87973dd-f66c-4f35-b875-5e0a0a47b3e7}', {'AbsoluteValue.hpp', 'AllFinite.hpp', 'BaseToDecimal.hpp', 'BinToNum.hpp', 'Cast.hpp', 'ComplexConjugate.hpp', 'ComplexConstructor.hpp', 'DecimalToBase.hpp', 'Exponential.hpp', 'Find.hpp', 'Flip.hpp', 'GridFunctions.hpp', 'Hypotenuse.hpp', 'ImagPart.hpp', 'IsApprox.hpp', 'IsEqual.hpp', 'IsEqualNaN.hpp', 'IsEqualTo.hpp', 'IsFinite.hpp', 'IsInf.hpp', 'IsMember.hpp', 'IsNaN.hpp', 'Logarithm10.hpp', 'Logarithm1p.hpp', 'Logarithm2.hpp', 'LowerTrianglePart.hpp', 'Modulo.hpp', 'NaturalLogarithm.hpp', 'Norm.hpp', 'NumToBin.hpp', 'Permute.hpp', 'RationalApproximation.hpp', 'RealPart.hpp', 'Remainder.hpp', 'Rotate90.hpp', 'Sign.hpp', 'Sqrt.hpp', 'SwapBytes.hpp', 'TruncateFunctions.hpp', 'UpperTrianglePart.hpp'});
  entries(end + 1) = ngen_entry('error_manager', 'nlsError_manager.vcxproj', '{d0ef0ceb-a3bd-44ab-91b3-f33db1870f8d}', {'Error.hpp', 'ErrorID.hpp', 'ErrorToStruct.hpp', 'MException.hpp', 'NelsonException.hpp', 'NewWithException.hpp', 'Warning.hpp', 'WarningIds.hpp'});
  entries(end + 1) = ngen_entry('i18n', 'nlsI18n.vcxproj', '{eca1e952-8391-4e71-9a91-0e7fd2854320}', {'i18n.hpp', 'i18nExtract.hpp', 'i18nJsonMerger.hpp', 'i18nJsonSort.hpp', 'nlsI18n_exports.hpp'});
  entries(end + 1) = ngen_entry('commons', 'nlsCommons.vcxproj', '{867f2f84-cc27-4bd8-b44b-5ef4f69c6e15}', {'BlasThreadScope.hpp', 'DynamicLibrary.hpp', 'FileSystemWrapper.hpp', 'LapackPrototypes.hpp', 'NelsonEditorSettings.hpp', 'NelsonSettingsScope.hpp', 'Nelson_VERSION.h', 'ParallelSort.hpp', 'ParallelTransform.hpp', 'SingletonHelper.hpp', 'SprintF.hpp', 'StringHelpers.hpp', 'UuidHelpers.hpp', 'lapack_eigen_config.hpp', 'nlsBuildConfig.h', 'omp_for_loop.hpp'});
  entries(end + 1) = ngen_entry('nelson_manager', 'nlsNelson_manager.vcxproj', '{e467b14f-0d56-4237-b649-eb5572b5e731}', {'DialogDirectories.hpp', 'NelsonConfiguration.hpp', 'RecentDirectories.hpp', 'WebDesktopBridge.hpp'});
  entries(end + 1) = ngen_entry('stream_manager', 'nlsStream_manager.vcxproj', '{1b461db6-82ea-4436-a674-d2975f184b90}', {'AnsiSgr.hpp', 'ArrayOfSerialization.hpp', 'BinaryStream.hpp', 'Diary.hpp', 'Endian.hpp', 'File.hpp', 'FileClose.hpp', 'FileError.hpp', 'FileGetLine.hpp', 'FileOpen.hpp', 'FileRead.hpp', 'FileRewind.hpp', 'FileSeek.hpp', 'FileSize.hpp', 'FileStream.hpp', 'FileTell.hpp', 'FileWrite.hpp', 'FilesManager.hpp', 'FscanFunction.hpp', 'Interface.hpp', 'MapFileRead.hpp', 'NelsonPrint.hpp', 'PrintfFunction.hpp', 'SscanfFunction.hpp', 'Stream.hpp'});
  entries(end + 1) = ngen_entry('sparse', 'nlsSparse.vcxproj', '{74cc7c51-0768-41e6-a973-6159633dcfbc}', {'CheckIJV.hpp', 'CtransposeSparseDouble.hpp', 'CtransposeSparseLogical.hpp', 'HorzCatSparseDouble.hpp', 'HorzCatSparseLogical.hpp', 'SparseConstructors.hpp', 'SparseDisplay.hpp', 'SparseImagPart.hpp', 'SparseNonZeros.hpp', 'SparseRealPart.hpp', 'SparseToIJV.hpp', 'SparseType.hpp', 'TransposeSparseDouble.hpp', 'TransposeSparseLogical.hpp', 'UminusSparse.hpp', 'VertCatSparseDouble.hpp', 'VertCatSparseLogical.hpp'});
  entries(end + 1) = ngen_entry('function_handle', 'nlsFunction_handle.vcxproj', '{b59306ba-6564-4625-98a4-b0d6492de972}', {'DisplayFunctionHandle.hpp', 'FunctionHandleIsEqual.hpp', 'StringToFunctionHandle.hpp'});
end
%=============================================================================
function e = ngen_entry(moduleName, vcxprojFile, guid, headers)
  e.module = moduleName;
  e.includeDir = ['$(SolutionDir)modules/', moduleName, '/src/include'];
  e.vcxproj = ['..\..\..\', moduleName, '\src\c\', vcxprojFile];
  e.guid = guid;
  e.headers = headers;
end
%=============================================================================
