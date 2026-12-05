using Newtonsoft.Json;

using System;
using System.Collections.Generic;
using System.IO;
using System.Linq;
using System.Windows.Forms;

namespace writer
{

    class Program
    {
        static readonly string DefaultPath = "settings.json";
        static readonly string Usage = 
            $"Usage: {AppDomain.CurrentDomain.FriendlyName} [--quiet] <settings file path>\n";

        static bool Quiet = false;

        static readonly string LogPath = Path.Combine(
            AppDomain.CurrentDomain.BaseDirectory, "writer.log");

        static void Exit(string msg)
        {
            if (Quiet)
            {
                // sem janela: quando roda via tarefa agendada / SYSTEM, um MessageBox
                // ficaria invisivel e travaria o processo para sempre
                try { File.AppendAllText(LogPath, $"[{DateTime.Now:s}] {msg}\n"); } catch { }
            }
            else
            {
                MessageBox.Show(msg, "Raw Accel writer");
            }
            Environment.Exit(1);
        }

        // Caminhos relativos sao resolvidos primeiro no diretorio atual e depois na
        // pasta do writer.exe (atalhos/tarefas costumam rodar com outro diretorio atual).
        static string Resolve(string path)
        {
            if (Path.IsPathRooted(path) || File.Exists(path)) return path;
            var besideExe = Path.Combine(AppDomain.CurrentDomain.BaseDirectory, path);
            return File.Exists(besideExe) ? besideExe : path;
        }

        static void Main(string[] args)
        {
            Quiet = args.Any(a => a == "--quiet" || a == "-q");
            args = args.Where(a => a != "--quiet" && a != "-q").ToArray();

            try
            {
                VersionHelper.ValidOrThrow();
            }
            catch (InteropException e)
            {
                Exit(e.Message);
            }

            try
            {
                if (args.Length != 1)
                {
                    if (File.Exists(DefaultPath))
                    {
                        Exit(Usage);
                    }
                    else
                    {
                        File.WriteAllText(DefaultPath, DriverConfig.GetDefault().ToJSON());
                        Exit($"{Usage}\n(generated default settings file '{DefaultPath}')");
                    }
                }
                else
                {
                    var result = DriverConfig.Convert(File.ReadAllText(Resolve(args[0])));
                    if (result.Item2 == null)
                    {
                        result.Item1.Activate();
                    }
                    else
                    {
                        Exit($"Bad settings:\n\n{result.Item2}");
                    }
                }
            }
            catch (FileNotFoundException e)
            {
                Exit(e.Message);
            }
            catch (JsonException e)
            {
                Exit($"Settings format invalid:\n\n{e.Message}");
            }
            catch (Exception e)
            {
                Exit($"Error:\n\n{e}");
            }
        }
    }
}
