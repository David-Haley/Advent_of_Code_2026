with Ada.Text_IO; use Ada.Text_IO;
with Ada.Command_Line; use Ada.Command_Line;
with Ada.Text_IO.Unbounded_IO; use Ada.Text_IO.Unbounded_IO;
with Ada.Strings.Unbounded; use Ada.Strings.Unbounded;
with Ada.Strings; use Ada.Strings;
with Ada.Strings.Maps; use Ada.Strings.Maps;
with Ada.Containers; use Ada.Containers;
with Ada.Containers.Vectors;
with Ada.Containers.Indefinite_Vectors;
with DJH.Execution_Time; use DJH.Execution_Time;

procedure December_11 is

   subtype Operands is Long_Long_Integer;
   subtype Addresses is Positive;

   Item_Number : constant := 2026;

   type Sources is record
      Immediate : Boolean;
      Operand : Operands;
   end record;

   type Operations is (Add, Subtract);

   type Tests is (Less_Than, Greater_Than);

   type Instructions (Conditional : Boolean) is record
      First, Second : Sources;
      Opperation : Operations;
      case Conditional is
         when False =>
            null;
         when True =>
            Test : Tests;
            Operand : Operands;
      end case; -- Conditional
   end record;

   package Program_Stores is new
     Ada.Containers.Indefinite_Vectors (Addresses, Instructions);
   use Program_Stores;

   subtype Large_Count is Long_Long_Integer range 0 .. Long_Long_Integer'Last;

   procedure Read_Input (Program_Store : out Program_Stores.Vector) is

      --  Each line has one of the following forms:
      --  acc = acc + X [if acc < Y | if acc > Y]
      --  acc = X - acc [if acc < Y | if acc > Y]
      --  An accumulator source is represented as (Immediate => False,
      --  Operand => 0), a value X as (Immediate => True, Operand => X).

      subtype Token_Indices is Positive range 1 .. 9;
      type Token_Arrays is array (Token_Indices) of Unbounded_String;

      function To_Source (Token : in Unbounded_String) return Sources is
        (if Token = "acc" then (Immediate => False, Operand => 0)
         else (Immediate => True,
               Operand => Operands'Value (To_String (Token))));

      Input_File : File_Type;
      Text : Unbounded_String;
      Token : Token_Arrays;
      Token_Count : Natural;
      Start : Positive;
      First : Positive;
      Last : Natural;
      Operation : Operations;
      Test : Tests;

   begin -- Read_Input
      if Argument_Count = 0 then
         Open (Input_File, In_File, "december_11.txt");
      else
         Open (Input_File, In_File, Argument (1));
      end if; -- Argument_Count = 0
      Clear (Program_Store);
      while not End_Of_File (Input_File) loop
         Get_Line (Input_File, Text);
         if Length (Text) > 0 and then
           Element (Text, Length (Text)) = ASCII.CR
         then
            Delete (Text, Length (Text), Length (Text));
         end if; -- Length (Text) > 0 and then Element (Text, ...
         if Length (Text) > 0 then
            --  Split into space separated tokens
            Token_Count := 0;
            Start := 1;
            loop -- Find tokens
               Find_Token (Text, To_Set (' '), Start, Outside, First, Last);
               exit when Last = 0;
               if Token_Count = Token_Indices'Last then
                  raise Data_Error with "Too many tokens in """ &
                    To_String (Text) & '"';
               end if; -- Token_Count = Token_Indices'Last
               Token_Count := @ + 1;
               Token (Token_Count) := Unbounded_Slice (Text, First, Last);
               exit when Last >= Length (Text);
               Start := Last + 1;
            end loop; -- Find tokens
            --  Check structure
            if not (Token_Count = 5 or else
                    (Token_Count = 9 and then Token (6) = "if" and then
                     Token (7) = "acc" and then
                     (Token (8) = "<" or else Token (8) = ">"))) or else
              Token (1) /= "acc" or else Token (2) /= "="
            then
               raise Data_Error with "Invalid instruction """ &
                 To_String (Text) & '"';
            end if; -- not (Token_Count = 5 or else ...
            if Token (4) = "+" then
               Operation := Add;
            elsif Token (4) = "-" then
               Operation := Subtract;
            else
               raise Data_Error with "Invalid operator in """ &
                 To_String (Text) & '"';
            end if; -- Token (4) = "+"
            if Token_Count = 5 then
               Append (Program_Store,
                       Instructions'(Conditional => False,
                                     First => To_Source (Token (3)),
                                     Second => To_Source (Token (5)),
                                     Opperation => Operation));
            else
               Test := (if Token (8) = "<" then Less_Than else Greater_Than);
               Append (Program_Store,
                       Instructions'(Conditional => True,
                                     First => To_Source (Token (3)),
                                     Second => To_Source (Token (5)),
                                     Opperation => Operation,
                                     Test => Test,
                                     Operand => Operands'Value
                                       (To_String (Token (9)))));
            end if; -- Token_Count = 5
         end if; -- Length (Text) > 0
      end loop; -- not End_Of_File (Input_File)
      Close (Input_File);
   end Read_Input;

   function Part_One (Program_Store : in Program_Stores.Vector;
                      Acc_In : in Operands) return Operands is

      --  Simple virtual machine to implement part one description

      Acc : Operands := Acc_In;
      Evaluate : Boolean;

   begin -- Part_One
      for I of Program_Store loop
         if I.Conditional then
            case I.Test is
               when Less_Than =>
                  Evaluate := Acc < I.Operand;
               when Greater_Than =>
                  Evaluate := Acc > I.Operand;
            end case; -- I.Test
         else
            Evaluate := True;
         end if; -- I.Conditional
         if Evaluate then
            if I.First.Immediate then
               if I.Second.Immediate then
                  raise Data_Error with
                    "Illegal operation only one operang can be immediate";
               else
                  case I.Opperation is
                     when Add =>
                        Acc := I.First.Operand + Acc;
                     when Subtract =>
                        Acc := I.First.Operand - Acc;
                  end case; -- I.Opperation
               end if; -- I.Second.Immediate
            else
               if I.Second.Immediate then
                  case I.Opperation is
                     when Add =>
                        Acc := Acc + I.Second.Operand;
                     when Subtract =>
                        Acc := Acc - I.Second.Operand;
                  end case; -- I.Opperation
               else
                  raise Data_Error with
                    "Illegal operation only one operand can be acc";
               end if; -- I.Second.Immediate
            end if; -- I.First.Immediate
         end if; -- Evaluate
      end loop; -- I of Program_Store
      return Acc;
   end Part_One;

   function Part_Two (Program_Store : in Program_Stores.Vector;
                      Acc_In : in Operands) return Large_Count is

      --  Works backwards from the final value of the accumulator, keeping the
      --  set of accumulator values which lead to the final value as a sorted
      --  list of disjoint intervals. Each instruction is either a translation
      --  (acc + c) or a reflection (c - acc), so the preimage of an interval
      --  under each branch of an instruction (executed or not executed) is a
      --  single interval. The number of intervals depends on the number of
      --  runs of location IDs, not on the number of location IDs.

      type Intervals is record
         Lo, Hi : Operands;
      end record; -- Intervals

      function "<" (Left, Right : Intervals) return Boolean is
        (Left.Lo < Right.Lo);

      package Interval_Lists is new
        Ada.Containers.Vectors (Positive, Intervals);
      use Interval_Lists;

      package Interval_Sort is new Interval_Lists.Generic_Sorting;

      procedure Add_Interval (S : in out Interval_Lists.Vector;
                              Lo, Hi : in Operands) is

      begin -- Add_Interval
         if Lo <= Hi then
            Append (S, Intervals'(Lo, Hi));
         end if; -- Lo <= Hi
      end Add_Interval;

      procedure Normalise (S : in out Interval_Lists.Vector) is

         --  Sorts the intervals and merges those which overlap or touch.

         Result : Interval_Lists.Vector;
         Current : Intervals;

      begin -- Normalise
         if not Is_Empty (S) then
            Interval_Sort.Sort (S);
            Current := First_Element (S);
            for I of S loop
               if I.Lo <= Current.Hi + 1 then
                  Current.Hi := Operands'Max (Current.Hi, I.Hi);
               else
                  Append (Result, Current);
                  Current := I;
               end if; -- I.Lo <= Current.Hi + 1
            end loop; -- I of S
            Append (Result, Current);
         end if; -- not Is_Empty (S)
         S := Result;
      end Normalise;

      function Preimage (I : in Instructions;
                         S : in Interval_Lists.Vector)
                         return Interval_Lists.Vector is

         Result : Interval_Lists.Vector;
         Reflect : Boolean;
         C, Lo, Hi : Operands;
         --  Range of acc for which the instruction executes
         Exec_Lo : Operands := Operands'First;
         Exec_Hi : Operands := Operands'Last;
         --  Range of acc for which the instruction is skipped
         Skip_Lo : Operands := Operands'First;
         Skip_Hi : Operands := Operands'Last;

      begin -- Preimage
         if I.First.Immediate = I.Second.Immediate then
            raise Data_Error with
              "Illegal operation exactly one operand must be acc";
         end if; -- I.First.Immediate = I.Second.Immediate
         if I.First.Immediate then
            --  c + acc or c - acc
            C := I.First.Operand;
            Reflect := I.Opperation = Subtract;
         else
            --  acc + c or acc - c
            Reflect := False;
            C := (if I.Opperation = Add then I.Second.Operand
                  else -I.Second.Operand);
         end if; -- I.First.Immediate
         if I.Conditional then
            case I.Test is
               when Less_Than =>
                  Exec_Hi := I.Operand - 1;
                  Skip_Lo := I.Operand;
               when Greater_Than =>
                  Exec_Lo := I.Operand + 1;
                  Skip_Hi := I.Operand;
            end case; -- I.Test
         end if; -- I.Conditional
         for R of S loop
            --  Instruction executed
            if Reflect then
               Lo := C - R.Hi;
               Hi := C - R.Lo;
            else
               Lo := R.Lo - C;
               Hi := R.Hi - C;
            end if; -- Reflect
            Add_Interval (Result, Operands'Max (Lo, Exec_Lo),
                          Operands'Min (Hi, Exec_Hi));
            --  Instruction skipped
            if I.Conditional then
               Add_Interval (Result, Operands'Max (R.Lo, Skip_Lo),
                             Operands'Min (R.Hi, Skip_Hi));
            end if; -- I.Conditional
         end loop; -- R of S
         Normalise (Result);
         return Result;
      end Preimage;

      S : Interval_Lists.Vector;
      Count : Large_Count := 0;

   begin -- Part_Two
      Append (S, Intervals'(Acc_In, Acc_In));
      for Pc in reverse First_Index (Program_Store) ..
        Last_Index (Program_Store)
      loop
         S := Preimage (Program_Store (Pc), S);
      end loop; -- Pc in reverse First_Index (Program_Store) ...
      for R of S loop
         Count := @ + (R.Hi - R.Lo + 1);
      end loop; -- R of S
      return Count;
   end Part_Two;

   Program_Store : Program_Stores.Vector;

begin -- December_11
   Read_Input (Program_Store);
   Put_Line ("Part One :" & Part_One (Program_Store, Item_Number)'Img);
   Put_CPU_Time;
   Put_Line ("Part Two :" & Part_Two (Program_Store, Item_Number)'Img);
   Put_CPU_Time;
end December_11;
