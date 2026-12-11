with Ada.Text_IO; use Ada.Text_IO;
with Ada.Command_Line; use Ada.Command_Line;
with Ada.Text_IO.Unbounded_IO; use Ada.Text_IO.Unbounded_IO;
with Ada.Strings.Unbounded; use Ada.Strings.Unbounded;
with Ada.Strings; use Ada.Strings;
with Ada.Strings.Maps; use Ada.Strings.Maps;
with Ada.Containers; use Ada.Containers;
with Ada.Containers.Ordered_Sets;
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
                      Acc_In : in Operands) return Count_Type is

      package Location_Sets is new Ada.Containers.Ordered_Sets (Operands);
      use Location_Sets;

      type Pre_Accs is record
         Possible : Boolean;
         Value : Operands;
      end record; -- Pre_Accs
      type Pre_Acc_Arrays is array (Boolean) of Pre_Accs;

      function Undo (I : in Instructions;
                        Result : in Operands) return Pre_Acc_Arrays is

         Pre_Acc_Array : Pre_Acc_Arrays;

      begin -- Undo
         Pre_Acc_Array (False).Value := Result;
         if I.First.Immediate then
            if I.Second.Immediate then
               raise Data_Error with
                 "Illegal operation only one operang can be immediate";
            else
               case I.Opperation is
                  when Add =>
                     Pre_Acc_Array (True).Value := Result - I.First.Operand;
                  when Subtract =>
                     Pre_Acc_Array (True).Value := I.First.Operand - Result;
               end case; -- I.Opperation
            end if; -- I.Second.Immediate
         else
            if I.Second.Immediate then
               case I.Opperation is
                  when Add =>
                     Pre_Acc_Array (True).Value := Result - I.Second.Operand;
                  when Subtract =>
                     Pre_Acc_Array (True).Value := Result + I.Second.Operand;
               end case; -- I.Opperation
            else
               raise Data_Error with
                 "Illegal operation only one operand can be acc";
            end if; -- I.Second.Immediate
         end if; -- I.First.Immediate
         if I.Conditional then
            --  Where conditional tests apply there can be a contradiction.
            --  For example: Acc = Acc + 50 if acc < 150 and the result is 200
            --  If the instruction executed the previous value would have to be
            --  150, since this is not less than than the value in the
            --  conditional test, this is a contradiction.
            Pre_Acc_Array (False) := (True, Result);
            case I.Test is
               when Less_Than =>
                  Pre_Acc_Array (True).Possible :=
                    Pre_Acc_Array (True).Value < I.Operand;
                  Pre_Acc_Array (False).Possible :=
                    Pre_Acc_Array (False).Value >= I.Operand;
               when Greater_Than =>
                  Pre_Acc_Array (True).Possible :=
                    Pre_Acc_Array (True).Value > I.Operand;
                  Pre_Acc_Array (False).Possible :=
                    Pre_Acc_Array (False).Value <= I.Operand;
            end case; -- I.Test
         else
            Pre_Acc_Array (False) := (False, 0);
            Pre_Acc_Array (True).Possible := True;
         end if; -- I.Conditional
         return Pre_Acc_Array;
      end Undo;

      procedure Expand (Program_Store : in Program_Stores.Vector;
                        Pc : in Addresses;
                        Result : in Operands;
                        Location_Set : in out Location_Sets.Set) is

         Pre_Acc_Array : constant Pre_Acc_Arrays :=
           Undo (Program_Store (Pc), Result);

      begin -- Expand
         if Pc = 1 then
            for T in Boolean loop
               if Pre_Acc_Array (T).Possible then
                  Include (Location_Set, Pre_Acc_Array (T).Value);
               end if; -- Pre_Acc_Array (T).Possible
               Put_Line (Length (Location_Set)'Img);
            end loop;
         else
            for T in Boolean loop
               if Pre_Acc_Array (T).Possible then
                  Expand (Program_Store, Pc - 1, Pre_Acc_Array (T).Value,
                          Location_Set);
               end if; -- Pre_Acc_Array (T).Possible
            end loop;
         end if; -- Pc = 1
      end Expand;

      Location_Set : Location_Sets.Set := Location_Sets.Empty_Set;

   begin -- Part_Two
      Expand (Program_Store, Last_Index (Program_Store), Acc_In, Location_Set);
      Put_Line (Location_Set'Img);
      return Length (Location_Set);
   end Part_Two;

   Program_Store : Program_Stores.Vector;

begin -- December_11
   Read_Input (Program_Store);
   Put_Line ("Part One :" & Part_One (Program_Store, Item_Number)'Img);
   Put_CPU_Time;
   Put_Line ("Part Two :" & Part_Two (Program_Store, Item_Number)'Img);
   Put_CPU_Time;
end December_11;
