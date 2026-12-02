with Ada.Text_IO; use Ada.Text_IO;
with Ada.Command_Line; use Ada.Command_Line;
with Ada.Text_IO.Unbounded_IO; use Ada.Text_IO.Unbounded_IO;
with Ada.Strings.Unbounded; use Ada.Strings.Unbounded;
with Ada.Containers; use Ada.Containers;
with Ada.Containers.Doubly_Linked_Lists;
with Ada.Containers.Ordered_Maps;
with DJH.Execution_Time; use DJH.Execution_Time;

procedure December_02 is

   type Colours is (R, O, Y, G, B, V);

   package Instruction_Lists is new
     Ada.Containers.Doubly_Linked_Lists (Colours);
   use Instruction_Lists;

   package Colour_Counts is new
     Ada.Containers.Ordered_Maps (Colours, Natural);
   use Colour_Counts;

   procedure Read_Input (Instruction_List : out Instruction_Lists.List) is

      Input_File : File_Type;
      Text : Unbounded_String;

   begin -- Read_Input
      Clear (Instruction_List);
      if Argument_Count = 0 then
         Open (Input_File, In_File, "december_02.txt");
      else
         Open (Input_File, In_File, Argument (1));
      end if; -- Argument_Count = 0
      Get_Line (Input_File, Text);
      for I in Positive range 1 .. Length (Text) loop
         Append (Instruction_List, Colours'Value (Slice (Text, I, I)));
      end loop; -- I in Positive range 1 .. Length (Text)
      Close (Input_File);
   end Read_Input;

   function Move_Distance (Current, Next : in Colours) return Natural is

   begin -- Move_Distance
      if Next > Current then
         return Colours'Pos (Next) - Colours'Pos (Current);
      else
         return Colours'Pos (Next) +
           Colours'Pos (Colours'Last) - Colours'Pos (Current) + 1;
      end if; -- Next > Current
   end Move_Distance;

   function Part_One (Instruction_List : in Instruction_Lists.List)
                      return Natural is

      Result : Natural := 0;
      Current : Colours := R;

   begin -- Part_One
      for I in Iterate (Instruction_List) loop
         Result := @ + Move_Distance (Current, Element (I));
         Current := Element (I);
      end loop; -- I in Iterate (Instruction_List)
      return Result;
   end Part_One;

   function Part_Two (Instruction_List : in Instruction_Lists.List)
                      return Natural is

      procedure Build (Instruction_List : in Instruction_Lists.List;
                       Colour_Count : out Colour_Counts.Map) is

      begin -- Build
         Clear (Colour_Count);
         for C in Iterate (Instruction_List) loop
            if Contains (Colour_Count, Element (C)) then
               Colour_Count (Element (C)) := @ + 1;
            else
               Insert (Colour_Count, Element (C), 1);
            end if; -- Contains (Colour_Count, Element (C))
         end loop; -- C in Iterate (Instruction_List)
      end Build;

      function Most_Distant (Current : Colours;
                             Colour_Count : in Colour_Counts.Map)
                             return Colours is

         Result : Colours := Current;
         Greatest : Natural := 0;

      begin -- Most_Distant
         for C in Iterate (Colour_Count) loop
            if Move_Distance (Current, Key (C)) > Greatest then
               Result := Key (C);
               Greatest := Move_Distance (Current, Key (C));
            end if; -- Move_Distance (Current, Key (C)) > Greatest
         end loop; -- C in Iterate (Colour_Count)
         return Result;
      end Most_Distant;

      Max_Step : constant Positive := Colours'Pos (Colours'Last) + 1;
      Result : Natural := 0;
      Current, Next : Colours := R;
      Colour_Count : Colour_Counts.Map;

   begin -- Part_Two
      Build (Instruction_List, Colour_Count);
      --  The example vvvvvv exposed an edge case that was not handled causing
      --  an exception to be raised in Part_Two.
      if not Contains (Colour_Count, Current) then
         Next := Most_Distant (Current, Colour_Count);
         Result := @ + Move_Distance (Current, Next);
         Colour_Count (Next) := @ - 1;
         --  Moving to Next has effectively used up one of the Next Colours
         --  elements, thus the count is reduced by one.
         Current := Next;
      end if; -- not Contains (Colour_Count, Current)
      loop -- Process one Colour
         Result := @ + Max_Step * (Colour_Count (Current));
         Delete (Colour_Count, Current);
         exit when Length (Colour_Count) = 0;
         Next := Most_Distant (Current, Colour_Count);
         Result := @ + Move_Distance (Current, Next);
         Colour_Count (Next) := @ - 1;
         --  Moving to Next has effectively used up one of the Next Colours
         --  elements, thus the count is reduced by one.
         Current := Next;
      end loop; -- Process one Colour
      return Result;
   end Part_Two;

   Instruction_List : Instruction_Lists.List;

begin -- December_02
   Read_Input (Instruction_List);
   Put_Line ("Part One :" & Part_One (Instruction_List)'Img);
   Put_CPU_Time;
   Put_Line ("Part Two :" & Part_Two (Instruction_List)'Img);
   Put_CPU_Time;
end December_02;
