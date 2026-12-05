with Ada.Text_IO; use Ada.Text_IO;
with Ada.Command_Line; use Ada.Command_Line;
with Ada.Text_IO.Unbounded_IO; use Ada.Text_IO.Unbounded_IO;
with Ada.Strings; use Ada.Strings;
with Ada.Strings.Fixed; use Ada.Strings.Fixed;
with Ada.Strings.Unbounded; use Ada.Strings.Unbounded;
with Ada.Strings.Maps; use Ada.Strings.Maps;
with Ada.Strings.Maps.Constants; use Ada.Strings.Maps.Constants;
with Ada.Containers.Indefinite_Vectors;
with Ada.Containers.Ordered_Sets;
with Ada.Containers.Indefinite_Ordered_Sets;
with DJH.Execution_Time; use DJH.Execution_Time;

procedure December_05 is

   type Button_Funcs is (Number, Multiply, Divide, Replace, Octal, Backspace);
   subtype Single_Digits is Natural range 0 .. 9;

   type Buttons (Button_Func : Button_Funcs) is record
      case Button_Func is
         when Number | Multiply | Divide =>
            A : Single_Digits;
         when Replace =>
            B, C : Single_Digits; -- A->B in problem description becomes B->C
         when Octal | Backspace =>
            null;
      end case; -- Button_Func
   end record; -- Buttons

   package Button_Lists is new
     Ada.Containers.Indefinite_Vectors (Positive, Buttons);
   use Button_Lists;

   package Number_Sets is new Ada.Containers.Ordered_Sets (Natural);
   use Number_Sets;

   package Caches is new Ada.Containers.Indefinite_Ordered_Sets (String);
   use Caches;

   package Natural_IO is new Ada.Text_IO.Integer_IO (Natural);

   procedure Read_Input (Button_List : out Button_Lists.Vector) is

      Input_File : File_Type;
      Text : Unbounded_String;
      Start_At, First : Positive;
      Last : Natural;
      Delimeter_Set : constant Character_Set := To_Set ("[ ]");

   begin -- Read_Input
      if Argument_Count = 0 then
         Open (Input_File, In_File, "december_05.txt");
      else
         Open (Input_File, In_File, Argument (1));
      end if; -- Argument_Count = 0
      Get_Line (Input_File, Text);
      Clear (Button_List);
      Start_At := 1;
      while Start_At < Length (Text) loop
         Find_Token (Text, Delimeter_Set, Start_At, Outside, First, Last);
         case Element (Text, First) is
            when '0' | '1' | '2' | '3' | '4' | '5' | '6' | '7' | '8' | '9' =>
               if First = Last then
                  declare -- Number Button
                     Button : Buttons (Number);
                  begin -- Number Button
                     Button.A :=
                       Single_Digits'Value (Slice (Text, First, Last));
                     Append (Button_List, Button);
                  end; -- Number Button
               else
                  declare -- Replace Button
                     Button : Buttons (Replace);
                  begin -- Replace Button
                     if Slice (Text, First + 1, First + 2) /= "->" then
                        raise Data_Error with "expected A->B found " &
                          Slice (Text, First, Last) & """";
                     end if; -- Slice (Text, First + 1, First + 2) /= "->"
                     Button.B :=
                       Single_Digits'Value (Slice (Text, First, First));
                     Button.C :=
                       Single_Digits'Value (Slice (Text, Last, Last));
                     Append (Button_List, Button);
                  end; -- Replace Button
               end if; -- First = Last
            when '*' =>
               declare -- Multiply Button
                  Button : Buttons (Multiply);
               begin -- Number Button
                  Button.A := Single_Digits'Value (Slice (Text, Last, Last));
                  Append (Button_List, Button);
               end; -- Number Button
            when '/' =>
               declare -- Divide Button
                  Button : Buttons (Divide);
               begin -- Divide Button
                  Button.A := Single_Digits'Value (Slice (Text, Last, Last));
                  Append (Button_List, Button);
               end; -- Divide Button
            when 'o' =>
               declare -- Octal Button
                  Button : Buttons (Octal);
               begin -- Octal Button
                  Append (Button_List, Button);
               end; -- Octal Button
            when 'b' =>
               declare -- Backspace Button
                  Button : Buttons (Backspace);
               begin -- Backspace Button
                  Append (Button_List, Button);
               end; -- Backspace Button
            when others =>
               raise Data_Error with "Unexpected text: """ &
                 Slice (Text, First, Last) & """";
         end case; -- Element (Text, First)
         Start_At := Last + 1;
      end loop;
      Close (Input_File);
   end Read_Input;

   function Press (Button : in Buttons;
                   State_In : in String) return String is

      function To_Char (N : in Single_Digits) return Character is
        (Character'Val (Character'Pos ('0') + N));

   begin -- Press
      case Button.Button_Func is
         when Number =>
            if Natural'Value (State_In) = 0 then
               declare -- Result
                  Result : constant String :=  1 * To_Char (Button.A);
               begin -- Result
                  return Result;
               end; -- Result
            else
               return State_In & To_Char (Button.A);
            end if; -- Natural'Value (State_In) = 0
         when Multiply =>
            return Trim (Natural'Image (Natural'Value (State_In) * Button.A),
                         Both);
         when Divide =>
            return Trim (Natural'Image (Natural'Value (State_In) / Button.A),
                         Both);
         when Replace =>
            declare -- Replace
               Result : String := State_In;
            begin -- Replace
               for I in Positive range Result'First .. Result'Last loop
                  if Result (I) = To_Char (Button.B) then
                     Result (I) := To_Char (Button.C);
                  end if; -- Result (I) = To_Char (Button.B)
               end loop; -- I in Positive range Result'First .. Result'Last
               return Result;
            end; -- Replace
         when Octal =>
            declare -- Octal
               Decimal : constant Natural := Natural'Value (State_In);
               Result : String (1 .. 10);
               Start_At, First : Positive;
               Last : Natural;
               Octal_Prefix : constant String := "8#";
            begin -- Octal
               Natural_IO.Put (Result, Decimal, 8);
               Start_At := Index (Result, Octal_Prefix) + Octal_Prefix'Length;
               Find_Token (Result, Decimal_Digit_Set, Start_At, Inside, First,
                           Last);
               return Result (First .. Last);
            end; -- Octal
         when Backspace =>
            if State_In'Length > 1 then
               return State_In (State_In'First .. State_In'Last - 1);
            else
               return "0";
            end if; -- State_In'Length > 1
      end case; -- Button.Button_Func
   end Press;

   procedure Build (Button_List : in Button_Lists.Vector;
                    Number_Set : out Number_Sets.Set) is

   begin -- Build
      Clear (Number_Set);
      --  One button presssed
      for I of Button_List loop
         Include (Number_Set, Natural'Value (Press (I, "0")));
      end loop; -- I of Button_List
      --  Two buttons pressed
      for I of Button_List loop
         for J of Button_List loop
            Include (Number_Set, Natural'Value (Press (I, Press (J, "0"))));
         end loop; -- J of Button_List
      end loop; -- I of Button_List
      --  Three buttons pressed
      for I of Button_List loop
         for J of Button_List loop
            for K of Button_List loop
               Include (Number_Set,
                        Natural'Value (Press (I, Press (J, Press (K, "0")))));
            end loop; -- K of Button_List
         end loop; -- J of Button_List
      end loop; -- I of Button_List
   end Build;

   procedure Build (Button_List : in Button_Lists.Vector;
                    State_In : in String;
                    Number_Set : in out Number_Sets.Set;
                    Cache : in out Caches.Set) is

      function Make_Key (B : Button_Lists.Cursor;
                         State_In : in String) return String is
         (To_Index (B)'Img & ":" & State_In);

   begin -- Build
      if State_In'Length <= 4 then
         Include (Number_Set, Natural'Value (State_In));
         for B in Iterate (Button_List) loop
            declare -- Press
               Key : constant String := Make_Key (B, State_In);
               State_Out : constant String := Press (Element (B), State_In);
            begin -- Press
               if not Contains (Cache, Key) then
                  Insert (Cache, Key);
                  Build (Button_List, State_Out, Number_Set, Cache);
               end if; -- not Contains (Cache, Key)
            end; -- Press
         end loop; -- B of Button_List
      end if; -- State_In'Length <= 4
   end Build;

   Button_List : Button_Lists.Vector;
   Number_Set : Number_Sets.Set;
   Sum : Natural := 0;
   Cache : Caches.Set := Caches.Empty_Set;

begin -- December_05
   Read_Input (Button_List);
   Build (Button_List, Number_Set);
   for N of Number_Set loop
      Sum := @ + N;
   end loop; -- N of Number_Set
   Put_Line ("Part One :" & Sum'Img);
   Put_CPU_Time;
   Sum := 0;
   Clear (Number_Set);
   Build (Button_List, "0", Number_Set, Cache);
   for N of Number_Set loop
      Sum := @ + N;
   end loop; -- N of Number_Set
   Put_Line ("Part Two :" & Sum'Img);
   Put_CPU_Time;
end December_05;
