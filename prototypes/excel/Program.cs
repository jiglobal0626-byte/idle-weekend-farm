using System.Runtime.InteropServices;
using System.Runtime.Versioning;
using Microsoft.CSharp.RuntimeBinder;

internal static class Program
{
    private sealed class Plot
    {
        public DateTime? Planted { get; private set; }
        public int Harvested { get; private set; }

        public int Remaining(DateTime now) => Planted is DateTime start
            ? Math.Max(0, (int)Math.Ceiling(15 - (now - start).TotalSeconds))
            : 0;

        public void Apply(string action, DateTime now)
        {
            if (action == "P" && Planted is null)
                Planted = now;
            else if (action == "H" && Planted is not null && Remaining(now) == 0)
            {
                Planted = null;
                Harvested += 4;
            }
        }
    }

    [STAThread]
    public static int Main(string[] args)
    {
        if (args.Contains("--test"))
        {
            var plot = new Plot();
            var now = DateTime.UtcNow;
            plot.Apply("P", now);
            plot.Apply("P", now.AddSeconds(3));
            plot.Apply("H", now.AddSeconds(14));
            if (plot.Harvested != 0 || plot.Remaining(now.AddSeconds(14)) != 1)
                return 1;
            plot.Apply("H", now.AddSeconds(15));
            plot.Apply("H", now.AddSeconds(16));
            if (plot.Harvested != 4 || plot.Planted is not null)
                return 1;
            Console.WriteLine("Planting, growth, and repeat harvest checks passed.");
            return 0;
        }

        if (!OperatingSystem.IsWindows())
            return 1;

        try
        {
            RunExcel();
            return 0;
        }
        catch (Exception error) when (error is COMException or InvalidOperationException or RuntimeBinderException)
        {
            Console.Error.WriteLine("Excel Farm could not continue. Desktop Microsoft Excel is required.");
            Console.Error.WriteLine(error.Message);
            Console.WriteLine("Press Enter to close.");
            Console.ReadLine();
            return 1;
        }
    }

    [SupportedOSPlatform("windows")]
    private static void RunExcel()
    {
        var excelType = Type.GetTypeFromProgID("Excel.Application")
            ?? throw new InvalidOperationException("Excel.Application is not registered.");
        dynamic excel = Activator.CreateInstance(excelType)!;
        excel.Visible = true;
        dynamic workbook = excel.Workbooks.Add();
        string workbookName = workbook.Name;
        dynamic sheet = workbook.Worksheets[1];
        sheet.Name = "Weekly Operations";
        sheet.Range["B:AF"].ColumnWidth = 3;
        sheet.Range["4:16"].RowHeight = 17;
        sheet.Range["B2"].Value2 = "Weekly Operations";
        sheet.Range["B2"].Font.Bold = true;
        sheet.Range["B4:AF16"].Interior.Color = Rgb(226, 239, 218);
        sheet.Range["P4:R16"].Interior.Color = Rgb(255, 242, 204);
        sheet.Range["B18"].Value2 = "Enter P to plant or H to harvest in a blue Action cell.";
        string[] starts = ["B", "F", "L", "R", "V", "AA"];
        string[] ends = ["E", "K", "Q", "U", "Z", "AF"];
        string[] headers = ["Field", "Crop", "Status", "Seconds", "Harvested", "Action"];
        for (var col = 0; col < starts.Length; col++)
        {
            for (var row = 20; row <= 24; row++)
                sheet.Range[$"{starts[col]}{row}:{ends[col]}{row}"].Merge();
            sheet.Range[$"{starts[col]}20"].Value2 = headers[col];
        }
        sheet.Range["B20:AF20"].Interior.Color = Rgb(217, 225, 242);
        sheet.Range["B20:AF20"].Font.Bold = true;
        sheet.Range["AA21:AF24"].Interior.Color = Rgb(221, 235, 247);
        excel.ActiveWindow.Zoom = 90;

        string[] beds = ["D5:N9", "T5:AD9", "D11:N15", "T11:AD15"];
        string[] labels = ["D5", "T5", "D11", "T11"];
        var plots = Enumerable.Range(0, 4).Select(_ => new Plot()).ToArray();
        var painted = new string?[plots.Length];
        var route = Enumerable.Range(5, 11).Concat(Enumerable.Range(6, 9).Reverse()).ToArray();
        string? previous = null;
        var step = 0;
        while (true)
        {
            try
            {
                if ((int)excel.Workbooks.Count == 0)
                {
                    excel.Quit();
                    return;
                }
                if ((string?)excel.ActiveWorkbook?.Name == workbookName)
                {
                    var now = DateTime.UtcNow;
                    for (var i = 0; i < plots.Length; i++)
                    {
                        var row = 21 + i;
                        var plot = plots[i];
                        dynamic actionCell = sheet.Range[$"AA{row}"];
                        var action = Convert.ToString((object?)actionCell.Value2)?.Trim().ToUpperInvariant();
                        if (action is "P" or "H")
                        {
                            actionCell.MergeArea.ClearContents();
                            plot.Apply(action, now);
                        }

                        var remaining = plot.Remaining(now);
                        var state = plot.Planted is null ? "Vacant" : remaining == 0 ? "Ready" : "Growing";
                        string display = $"{state}/{remaining}/{plot.Harvested}";
                        if (painted[i] == display)
                            continue;
                        sheet.Range[beds[i]].Interior.Color = state switch
                        {
                            "Ready" => Rgb(169, 208, 142),
                            "Growing" => Rgb(198, 224, 180),
                            _ => Rgb(221, 217, 196)
                        };
                        sheet.Range[labels[i]].Value2 = (double)(i + 1);
                        sheet.Range[$"B{row}"].Value2 = (double)(i + 1);
                        sheet.Range[$"F{row}"].Value2 = plot.Planted is null ? "-" : "Lettuce";
                        sheet.Range[$"L{row}"].Value2 = state;
                        sheet.Range[$"R{row}"].Value2 = (double)remaining;
                        sheet.Range[$"V{row}"].Value2 = (double)plot.Harvested;
                        painted[i] = display;
                    }

                    if (previous is not null)
                    {
                        sheet.Range[previous].ClearContents();
                        sheet.Range[previous].Interior.Color = Rgb(255, 242, 204);
                    }
                    var current = $"Q{route[step]}";
                    sheet.Range[current].Interior.Color = Rgb(112, 173, 71);
                    sheet.Range[current].Value2 = "o";
                    previous = current;
                    step = (step + 1) % route.Length;
                }
            }
            catch (COMException error) when (error.HResult is -2147418111 or -2147417846 or -2146777998)
            {
                // A cell edit or a modal dialog can temporarily make Excel busy.
            }
            catch (COMException error) when (error.HResult is -2147023174 or -2147417848)
            {
                // Excel was closed while the runner was polling.
                return;
            }
            Thread.Sleep(400);
        }
    }

    private static int Rgb(int red, int green, int blue) => red + (green << 8) + (blue << 16);
}
