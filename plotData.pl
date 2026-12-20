#!/usr/bin/perl

use strict;
use Scalar::Util qw(looks_like_number);
use POSIX ();

my @xAxisData;
my @yAxisNames;
my @yAxisType; # 0: string array, 1: numerical, 2: fixed range
my @yAxisDataArrays;
my @yAxisDataMin;
my @yAxisDataMax;
my @yAxisDataUniqueValues;
my $startTime = 0;
my $endTime = 0;
my $numVisible = 2;
my $useUsec = 0;

my $idx;
my $xValue;
my $yValue;
my $valCount;

my @colors = ("orange", "green", "red", "blue", "brown", "purple", "palevioletred", "mediumvioletred", "darkolivegreen", "plum", "olive", "salmon", "slateblue", "gray", "teal", "gold", "deeppink", "saddlebrown", "dodgerblue", "black");
my $numColors = scalar @colors;
my @sides = ("right", "left");
my $numSides = scalar @sides;

my %range = (
  "posX" => [0, 144],
  "posY" => [0, 144],
  "ProjectedX" => [0, 144],
  "ProjectedY" => [0, 144],
  "shooterTarget" => [0, 2500],
  "shooterActual" => [0, 2500],
  "shooterAdjust" => [0, 2500],
  "shooterThrottle" => [0, 1],
  "turretTargetAngle" => [0, 360],
  "turretActual" => [0, 360],
);

sub categoryCmpValues
{
    return $a <=> $b if(looks_like_number($a) && looks_like_number($b));

    return $a cmp $b;
}

sub generateHTML
{
    my $outputFileName = $_[0];
    my $chartName = $outputFileName;
    $chartName =~ s/\.html$//;

    # Print HTML file output using plotly javascript
    open(OUTFILE, ">$outputFileName") or die "Cannot open $outputFileName for writing\n";

    print OUTFILE <<BEGIN_HTML;
<!DOCTYPE html>
<html>
<head>
    <script src="https://cdn.plot.ly/plotly-latest.min.js"></script>
    <link rel="stylesheet" type="text/css" href="https://cdn.jsdelivr.net/bootstrap/3/css/bootstrap.css" />
    <style>
        .viewParameters {
            width: 98vw;
            height: 98vh;
        }
    </style>
</head>

<body>
        <div id="data_elem1" class="container-fluid"></div>
        <script>
            (function () {
BEGIN_HTML

    # Generate variable xvals
    print OUTFILE "\
                var xvals = [";
    foreach $xValue (@xAxisData)
    {
        if(!looks_like_number($xValue)){ print OUTFILE "\"$xValue\","; }
        else { print OUTFILE "$xValue,"; }
    }
    print OUTFILE "];\n";

    # Generate variable plotly_data
    print OUTFILE "\
                var plotly_data = [";
    foreach $idx (0..$#yAxisNames)
    {
        my $yIdx = $idx+1;
        print OUTFILE "\
                {\
                    name:\"$yAxisNames[$idx]\",\
                    type:\"line\",\
                    x:[],\
                    y:[";
        foreach $yValue (@{$yAxisDataArrays[$idx]})
        {
            if(!looks_like_number($yValue)) { print OUTFILE "\"$yValue\","; }
            else { print OUTFILE "$yValue,"; }

            if($yAxisType[$idx])
            {
                if(defined $range{$yAxisNames[$idx]})
		{
                    $yAxisDataMin[$idx] = $range{$yAxisNames[$idx]}[0];
                    $yAxisDataMax[$idx] = $range{$yAxisNames[$idx]}[1];
		    $yAxisType[$idx] = 2;
		}
		else
		{
                    $yAxisDataMin[$idx] = $yValue if($yAxisDataMin[$idx] eq "");
                    $yAxisDataMax[$idx] = $yValue if($yAxisDataMax[$idx] eq "");

                    $yAxisDataMin[$idx] = $yValue if($yAxisDataMin[$idx] > $yValue);
                    $yAxisDataMax[$idx] = $yValue if($yAxisDataMax[$idx] < $yValue);
		}
            }
        }
        print OUTFILE "],\
                    yaxis:\"y$yIdx\",\
                    line:\{color:\"$colors[$idx % $numColors]\"},";
        if($idx >= $numVisible)
        {
            print OUTFILE "\
                    visible:\"legendonly\",";
        }
        print OUTFILE "\
                },";
    }
    print OUTFILE "\
                ];\n";

    # Populate the x values for each emement of plotly_data
    print OUTFILE "\
                for(let i=0; i<plotly_data.length; i++)
                {
                    for(let j=0; j<xvals.length; j++)
                    {
                        plotly_data[i].x.push(xvals[j]);
                    }
                }\n";

    print OUTFILE "\
                var plotly_layout = {\
                    legend:{orientation:\"h\", x:0, y:1.02, yanchor:\"bottom\"},\
                    title:{text:\"$chartName\"},\
                    xaxis:{autorange:true,domain:[0.05,0.95],nticks:10,showgrid:true,tickcolor:\"#000\",tickfont:{size:7},ticklen:5,tickmode:\"auto\",tickwidth:0.5,type:\"category\",range:[-1,", $#xAxisData + 2, "]},";
    foreach $idx (0..$#yAxisNames)
    {
        my $axisName = "yaxis";
        $axisName .= ($idx + 1) if($idx > 0);
	my $autorange = "true";
	$autorange = "false" if($yAxisType[$idx] > 1);
        print OUTFILE "\
                    $axisName:{autorange:$autorange,";
        print OUTFILE "overlaying:\"y\"," if($idx > 0);
	my $position = ($idx % 2) ? 1 + 0.02 * $idx / 2 : 0 - 0.02 * $idx / 2;
        print OUTFILE "position:$position," if($idx > 1);
        print OUTFILE "side:\"$sides[$idx % $numSides]\",tickfont:\{color:\"$colors[$idx % $numColors]\"\},zeroline:false,";
        if($yAxisType[$idx] == 2)
        {
            my $minValue = $yAxisDataMin[$idx]; 
            my $maxValue = $yAxisDataMax[$idx];
            print OUTFILE "type:\"linear\",range:\[$minValue,$maxValue\],";
        }
        elsif($yAxisType[$idx] == 1)
        {
            my $minValue = $yAxisDataMin[$idx] - ($yAxisDataMax[$idx] - $yAxisDataMin[$idx]) * 0.05;
            my $maxValue = $yAxisDataMax[$idx] + ($yAxisDataMax[$idx] - $yAxisDataMin[$idx]) * 0.05;
            print OUTFILE "type:\"linear\",range:\[$minValue,$maxValue\],";
        }
        else
        {
            print OUTFILE "type:\"category\",categoryorder:\"array\",categoryarray:\[";
            $valCount = 0;
            my $prevVal;
            foreach my $val (sort categoryCmpValues (@{$yAxisDataArrays[$idx]}))
            {
                next if($val eq $prevVal);
                $prevVal = $val;

                if(!looks_like_number($val)) { print OUTFILE "\"$val\","; }
                else { print OUTFILE "$val,"; }
                $valCount++;
            }
            print OUTFILE "\],range:\[-1, $valCount\],";
        }
        print OUTFILE "visible:false," if($idx >= $numVisible);
        print OUTFILE "\},";
    }
    print OUTFILE "\
                };\n";

    print OUTFILE <<END_HTML;
                var currGraph = document.getElementById("data_elem1");
                Plotly.newPlot(currGraph, plotly_data, plotly_layout, {
                    queueLength: 7,
                    responsive: true
                });

                currGraph.on('plotly_legendclick', function(data) {
                   layout = data.layout

                   update_axis = 'yaxis'
                   if (data.curveNumber != 0) {
                      update_axis += data.curveNumber + 1;
                   }

                   shouldNotHideAxis = false;
                   if (
                     layout[update_axis].visible !== undefined
                     && layout[update_axis].visible == false
                   ) {
                      shouldNotHideAxis = true;
                   }

                   layout_updates = {};
                   layout_updates[update_axis + '.visible'] = shouldNotHideAxis;
                   Plotly.update(
                       document.getElementById('data_elem1'),
                       null, layout_updates
                   );
               });
            })()
        </script>
</body>
</html>
END_HTML

    close(OUTFILE);
}


if($#ARGV < 0 || $ARGV[0] eq "-h")
{
    print "Usage: $0 <opts> <param1> <param2> .... <inputFile>\n";
    print "\tInput file should be csv with 1st column as time and with header line.\n";
    print "\tParam names are exact match of the first word in the header names e.g., \"Tx_LO\" matches  \"Tx_LO\" and \"Tx_LO (GHz)\".\n";
    print "\tOptional Paramters\n";
    print "\t\t-n:<num> - Only first few paramters will be visible, and rest will be available to turn on\n";
    exit;
}


my $inputFile = pop @ARGV;
my $outputFile = $inputFile;
$outputFile =~ s/\.csv$//;
$outputFile =~ s/CSV\//HTML\//;
my $outputFile2 = $inputFile;
$outputFile2 =~ s/CSV\//CSV2\//;

while($ARGV[0] =~ /^-([senu]):*(.*)/)
{
    my $opt = $1;
    my $val = $2;
    my $len;
    if($opt eq "n")
    {
       $numVisible = $val;
    }

    shift(@ARGV);
}
$outputFile .= ".html";

open(INFILE, $inputFile) or die "Cannot open $inputFile for reading\n";
my @statsFields;
my $line = <INFILE>;
$line =~ s/\s+$//;
my @headerNames = split(/\,\s*/, $line);
my @yAxisIdxs;

my @paramNames = @ARGV;
@paramNames = @headerNames if($#paramNames < 0);
$numVisible = $#paramNames+1 if($numVisible <= 0);

# Parse header line to find indexes of the parameters to be plotted
foreach my $paramName (@paramNames)
{
    foreach my $i (1..@headerNames)
    {
        if($headerNames[$i] =~ /^$paramName$/ || $headerNames[$i] =~ /^$paramName\s/)
        {
            push(@yAxisIdxs, $i);
            push(@yAxisNames, $headerNames[$i]);
            push(@yAxisType, 1); # Initialize as linear. While parsing data if any value is non-numerical, change it to category
            push(@yAxisDataMin, "");
            push(@yAxisDataMax, "");
            last;
        }
    }
}

my $loopTimeIdx = $#yAxisNames + 2;
push(@yAxisIdxs, $loopTimeIdx);
push(@yAxisNames, "loopTime");
push(@yAxisType, 1); # Initialize as linear. While parsing data if any value is non-numerical, change it to category
push(@yAxisDataMin, "");
push(@yAxisDataMax, "");

my $shooterErrorIdx = $#yAxisNames + 2;
push(@yAxisIdxs, $shooterErrorIdx);
push(@yAxisNames, "shooterError");
push(@yAxisType, 1); # Initialize as linear. While parsing data if any value is non-numerical, change it to category
push(@yAxisDataMin, "");
push(@yAxisDataMax, "");

my $turretActualIdx = $#yAxisNames + 2;
push(@yAxisIdxs, $turretActualIdx);
push(@yAxisNames, "turretActual");
push(@yAxisType, 1);
push(@yAxisDataMin, "");
push(@yAxisDataMax, "");

my $turretErrorIdx = $#yAxisNames + 2;
push(@yAxisIdxs, $turretErrorIdx);
push(@yAxisNames, "turretError");
push(@yAxisType, 1);
push(@yAxisDataMin, "");
push(@yAxisDataMax, "");

my $robotSpeedIdx = $#yAxisNames + 2;
push(@yAxisIdxs, $robotSpeedIdx);
push(@yAxisNames, "robotSpeed");
push(@yAxisType, 1);
push(@yAxisDataMin, "");
push(@yAxisDataMax, "");

# Read all the data first
my @allRows;
while($line = <INFILE>)
{
    $line =~ s/\s+$//;
    next if($line eq "");
    push @allRows, [split(/\,\s*/, $line)];
}
close(INFILE);

# Find the target angle and encoder columns
my $targetCol = -1;
my $relPosCol = -1;
foreach my $i (0..$#headerNames)
{
    $targetCol = $i if($headerNames[$i] eq "turretTargetAngle");
    $relPosCol = $i if($headerNames[$i] eq "turretRelPosition");
}

# Encoder mapping. The encoder has 8192 counts/rev, its zero is arbitrary at startup and it
# increases in the direction opposite to turretTargetAngle:
#   turretActual = turretOffset - turretRelPosition * 360 / 8192  (mod 360)
# The offset is found from periods where both target and encoder are static (target == actual there).
my $countsPerRev = 8192;
my $degPerCount = 360.0 / $countsPerRev;
my $staticTargetTol = 0.1;  # degrees
my $staticCountTol = 2;     # counts
my $minStaticSamples = 3;
my $turretOffset = 0;
my $pi = 3.14159265358979;

sub wrap180
{
    my $a = $_[0];
    $a -= 360 * POSIX::floor(($a + 180) / 360);
    return $a;
}

sub wrap360
{
    my $a = $_[0];
    $a -= 360 * POSIX::floor($a / 360);
    return $a;
}

if($targetCol >= 0 && $relPosCol >= 0)
{
    my @runOffsets;
    my $runLen = 0;
    my @runSum;
    my ($sumSin, $sumCos, $totalWeight) = (0, 0, 0);
    my $numRuns = 0;

    my $flush = sub {
        if($runLen >= $minStaticSamples)
        {
            # circular mean of the offsets in this run, weighted by run length
            my ($s, $c) = (0, 0);
            foreach my $o (@runOffsets) { $s += sin($o * $pi / 180); $c += cos($o * $pi / 180); }
            my $mean = atan2($s, $c) * 180 / $pi;
            $sumSin += $runLen * sin($mean * $pi / 180);
            $sumCos += $runLen * cos($mean * $pi / 180);
            $totalWeight += $runLen;
            $numRuns++;
        }
        @runOffsets = ();
        $runLen = 0;
    };

    foreach my $i (0..$#allRows)
    {
        my $t = $allRows[$i][$targetCol];
        my $r = $allRows[$i][$relPosCol];
        next if(!looks_like_number($t) || !looks_like_number($r));
        my $offset = $t + $r * $degPerCount;

        if($i > 0 && $runLen > 0
           && abs(wrap180($t - $allRows[$i-1][$targetCol])) <= $staticTargetTol
           && abs($r - $allRows[$i-1][$relPosCol]) <= $staticCountTol)
        {
            push @runOffsets, $offset;
            $runLen++;
        }
        else
        {
            $flush->();
            push @runOffsets, $offset;
            $runLen = 1;
        }
    }
    $flush->();

    if($totalWeight > 0)
    {
        $turretOffset = wrap360(atan2($sumSin, $sumCos) * 180 / $pi);
        printf STDERR "Turret mapping: offset %.3f deg found from %d static periods (%d samples)\n", $turretOffset, $numRuns, $totalWeight;
    }
    else
    {
        print STDERR "Warning: no static periods found for turret mapping, using offset 0\n";
    }
}

open (OUTFILE2, ">$outputFile2");
print OUTFILE2 "time,posX,posY,heading,shooterTarget,shooterActual,shooterThrottle,turretTargetAngle,turretRelPosition,turretVelocity,transferVelocity,loopTime,shooterError,turretActual,turretError,robotSpeed\n";

# Parse each line and collect data to be plotted
my $startTimeNum = 0;
my $curTimeNum;
my $prevTimeNum = 0;
my $shooterError = 0;
my ($posXCol, $posYCol) = (-1, -1);
foreach my $i (0..$#headerNames)
{
    $posXCol = $i if($headerNames[$i] eq "posX");
    $posYCol = $i if($headerNames[$i] eq "posY");
}
my ($prevPosX, $prevPosY);
foreach my $row (@allRows)
{
    @statsFields = @$row;

    if($startTimeNum == 0)
    {
    	$startTimeNum = $statsFields[0];
    }

    $curTimeNum = $statsFields[0] - $startTimeNum;
    my $loopTime = $curTimeNum - $prevTimeNum;
    push @statsFields, $loopTime;
    $prevTimeNum = $curTimeNum;

    $shooterError = $statsFields[5] - $statsFields[4] if($statsFields[5] > 0);
    push @statsFields, $shooterError;

    my $turretActual = "";
    my $turretError = "";
    if($targetCol >= 0 && $relPosCol >= 0 && looks_like_number($statsFields[$relPosCol]) && looks_like_number($statsFields[$targetCol]))
    {
        $turretActual = wrap360($turretOffset - $statsFields[$relPosCol] * $degPerCount);
        $turretError = wrap180($turretActual - $statsFields[$targetCol]);
    }
    push @statsFields, $turretActual;
    push @statsFields, $turretError;

    # robotSpeed in inches/sec from change in posX/posY; time is in msec
    my $robotSpeed = 0;
    if($posXCol >= 0 && $posYCol >= 0 && defined $prevPosX && $loopTime > 0)
    {
        my $dx = $statsFields[$posXCol] - $prevPosX;
        my $dy = $statsFields[$posYCol] - $prevPosY;
        $robotSpeed = sqrt($dx * $dx + $dy * $dy) / $loopTime * 1000;
    }
    $prevPosX = $statsFields[$posXCol];
    $prevPosY = $statsFields[$posYCol];
    push @statsFields, $robotSpeed;

    shift @statsFields;
    unshift @statsFields, $curTimeNum;
    print OUTFILE2 join(",", @statsFields), "\n";

    push @xAxisData, $curTimeNum;

    foreach $idx (0..$#yAxisIdxs)
    {
        push @{$yAxisDataArrays[$idx]}, $statsFields[$yAxisIdxs[$idx]];
        $yAxisType[$idx] = 0 if($yAxisType[$idx] && $statsFields[$yAxisIdxs[$idx]] ne "" && !looks_like_number($statsFields[$yAxisIdxs[$idx]]));
    }
}
close(OUTFILE2);

&generateHTML($outputFile);
